import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:markdown/markdown.dart' as md;

import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart'
    show LineMarks, LineRun, wordRunsOf;
import 'package:ruddr_client/word_edits.dart';

import 'files.dart' show fileLinesOf;
import 'markdown_edits.dart';
import 'review.dart';

// A Markdown file's change read as the page the file makes (review.md, *A
// Markdown file reads as its page*; design page 143): the file's blocks at
// both its ends, told apart by the lines the review's change removes and
// adds, never by a diff of the file's own. What a page can't draw stays the
// lines it is.

/// How a part of the page stands in its file's change.
enum PageStands {
  /// As it stood: around the change, or between two.
  same,

  /// Once, most of its words staying: what went struck beside what came.
  edited,

  /// Gone, or rewritten, over what came in its place.
  gone,

  /// New, or rewritten, under what went.
  came;

  bool get changed => this != same;
}

/// What a word of a block changed at one place is to its reader.
enum PageWord {
  stays,
  went,
  came,

  /// A link's address, which went or came while the link's words stayed.
  addressWent,
  addressCame,
}

/// Some words of a block, drawn alike, from [at] of the block's text at the end
/// they're of; none for what the page puts among them, as a room or a link's
/// address.
typedef PagePiece = ({PageWord word, LineRun run, int? at});

/// The words of a block, or of one of a table's row's cells: a block's lines
/// joined as a page joins them, its own breaks kept.
final class PageWords {
  PageWords(this.runs, {this.places});

  final List<LineRun> runs;

  /// Where each letter of [text] stands in the file, for a caret in them; null
  /// where that can't be told.
  final MarkdownPlaces? places;

  late final String text = [for (final run in runs) run.words].join();

  /// Its words as the code's reading of a change's words has them
  /// ([wordEditsOf]), each where it stands in [text].
  late final List<EditWord> _words = switch (wordEditsOf([
    (side: EditSide.removed, text: text),
  ])) {
    [final whole] => whole.removed,
    _ => const [],
  };

  /// How many of each word it holds.
  late final Map<String, int> _counts = () {
    final counts = <String, int>{};
    for (final (line: _, :start, :end) in _words) {
      final word = text.substring(start, end);
      counts[word] = (counts[word] ?? 0) + 1;
    }
    return counts;
  }();

  LineMarks _marksAt(int offset) => _runAt(offset)?.marks ?? const LineMarks();

  /// Where the link that the letter at [offset] is of goes; null for none.
  String? linkAt(int offset) => _marksAt(offset).link;

  /// The words of the run that [offset] is in.
  String? _wordsAt(int offset) => _runAt(offset)?.words;

  LineRun? _runAt(int offset) {
    var from = 0;
    for (final run in runs) {
      from += run.words.length;
      if (offset < from) return run;
    }
    return null;
  }

  /// Its runs from [start] to [end], as [word] is read.
  List<PagePiece> _pieces(PageWord word, int start, int end) {
    final pieces = <PagePiece>[];
    var from = 0;
    for (final run in runs) {
      final to = from + run.words.length;
      final first = math.max(start, from);
      final last = math.min(end, to);
      if (first < last) {
        pieces.add((
          word: word,
          run: first == from && last == to
              ? run
              : LineRun(
                  run.words.substring(first - from, last - from),
                  run.marks,
                ),
          at: first,
        ));
      }
      from = to;
    }
    return pieces;
  }

  /// All of it, as [word] is read.
  List<PagePiece> read(PageWord word) => _pieces(word, 0, text.length);

  /// Whether [other] is the same words, with the same marks.
  bool _drawnAs(PageWords other) {
    if (identical(this, other)) return true;
    if (runs.length != other.runs.length) return false;
    for (final (at, LineRun(:words, :marks)) in runs.indexed) {
      final its = other.runs[at];
      if (its.words != words ||
          !its.marks.drawsAs(marks) ||
          its.marks.link != marks.link ||
          its.marks.picture != marks.picture) {
        return false;
      }
    }
    return true;
  }
}

/// A block of the page at one end of the file: a heading, a paragraph, a
/// table's row, a code block's line, a rule; or one line of what a page can't
/// draw ([written]). Its own [lines]; and those it answers for, [reach]: the
/// blank ones after it too, a code block's fences and a table's line under
/// its head, so that every line of the file is one block's.
final class PageBlock {
  PageBlock(
    this.block,
    this.lines,
    this.reach, {
    this.begins = 0,
    List<PageWords>? words,
  }) : _given = words;

  /// Its words as whoever made it has them, where they aren't its own as they
  /// stand: with the room you've just typed after them.
  final List<PageWords>? _given;

  /// How many of what it stands in begin with it, the innermost of them: its
  /// item's, whose number or dot it's drawn after.
  final int begins;
  final MarkdownBlock block;
  final FileLines lines;
  final FileLines reach;

  bool get written => block is MarkdownWritten;

  /// Whether it's a link's definition, which a page draws nothing of, as GitHub
  /// does, but where a change touches it, and where you type (A764).
  bool get defines => switch (block) {
    MarkdownWritten(kind: MarkdownUndrawn.definition) => true,
    _ => false,
  };

  /// The one of GitHub's alerts that begins with it, whose name stands over its
  /// words (A714); none for any other. An alert is never in anything else.
  AlertKind? get alert => switch (block.within.firstOrNull) {
    MarkdownQuote(:final alert) when begins == block.within.length => alert,
    _ => null,
  };

  /// Its words, a cell's each for a table's row.
  late final List<PageWords> words =
      _given ??
      switch (block) {
        MarkdownHeading(:final node, :final places) ||
        MarkdownParagraph(
          :final node,
          :final places,
        ) => [PageWords(wordRunsOf(node.children ?? const []), places: places)],
        MarkdownRow(:final node, :final places) => [
          for (final (at, cell)
              in (node.children ?? const <md.Node>[])
                  .whereType<md.Element>()
                  .indexed)
            PageWords(
              wordRunsOf(cell.children ?? const []),
              places: places.elementAtOrNull(at),
            ),
        ],
        MarkdownCodeLine(:final text, :final places) => [
          PageWords([LineRun(text)], places: places),
        ],
        MarkdownBreak() || MarkdownWritten() => const [],
      };

  late final int _count = words.fold(
    0,
    (sum, each) => sum + each._words.length,
  );

  /// The picture it is, by where that is and where a click on it leads; none for
  /// any other.
  (String, String?)? get _picture => switch (block) {
    MarkdownParagraph(:final picture?) => (picture.address, picture.link),
    _ => null,
  };

  /// Its item's number in its list, which it's drawn after; none for any other.
  int? get _number => block.within.whereType<MarkdownItem>().lastOrNull?.number;

  /// What it looks like but for its words: two blocks of different looks are
  /// never one block edited.
  late final Object _look = (
    switch (block) {
      MarkdownHeading(:final level) => ('heading', level),
      // A picture and the prose that took its place are two blocks, each drawn
      // as it is at its own end.
      MarkdownParagraph(:final picture) => (
        picture == null ? 'paragraph' : 'picture',
        0,
      ),
      MarkdownRow(:final isHead) => ('row', isHead ? 1 : 0),
      MarkdownCodeLine() => ('code', 0),
      MarkdownBreak() => ('rule', 0),
      MarkdownWritten() => ('written', 0),
    },
    [
      for (final holder in block.within)
        switch (holder) {
          MarkdownQuote(:final alert) => '>${alert?.name ?? ''}',
          MarkdownItem(:final number, :final checked) =>
            '${number == null ? '-' : '1'}${checked ?? ''}',
        },
    ].join(' '),
  );

  /// What it's a piece of, as pieces of one stand together: a code block, a
  /// table, a quote or what a page can't draw; a list for any of its items'
  /// blocks; itself for any other.
  Object get _of => switch (block) {
    _ when block.within.firstOrNull is MarkdownItem => _Kind.list,
    _ when block.within.firstOrNull is MarkdownQuote => block.within.first,
    MarkdownCodeLine(:final code) => code,
    MarkdownRow(:final table) => table,
    MarkdownWritten() => block,
    _ => this,
  };

  _Kind get _kind => switch (block) {
    _ when block.within.firstOrNull is MarkdownItem => _Kind.list,
    _ when block.within.firstOrNull is MarkdownQuote => _Kind.quote,
    MarkdownHeading() => _Kind.heading,
    MarkdownParagraph() => _Kind.paragraph,
    MarkdownRow() => _Kind.table,
    MarkdownCodeLine() => _Kind.code,
    MarkdownBreak() => _Kind.rule,
    MarkdownWritten() => _Kind.written,
  };

  /// The code block or the table it's drawn in, whose ground and columns its
  /// rows share; none for any other.
  Object? get _card => switch (block) {
    MarkdownCodeLine(:final code) => code,
    MarkdownRow(:final table) => table,
    _ => null,
  };
}

enum _Kind { heading, paragraph, list, quote, table, code, rule, written }

/// A part of the page a file's change makes, in its order down the page: a
/// block that [stands] as it did, one edited, or one gone or new.
@immutable
final class PagePart {
  const PagePart({
    required this.stands,
    this.was,
    this.now,
    this.pieces = const [],
    this.changes = const [],
    this.edits = const [],
    this.wasLines,
    this.nowLines,
    this.stoodOn,
    this.card,
    this.sign,
    this.joins = false,
    this.joined = false,
    this._like,
  });

  final PageStands stands;

  /// It at the file's base and at its head: both for one edited, the base's
  /// alone for one gone, the head's alone for any other.
  final PageBlock? was;
  final PageBlock? now;

  /// Its words with what went and what came among them, one edited; a cell's
  /// each, for a table's row.
  final List<List<PagePiece>> pieces;

  /// Which of its file's changes hold it, by their places among them: the one
  /// it's in, or around, or both where two meet in it; none for one between
  /// two.
  final List<int> changes;

  /// Those of them that edit it: that take a line of it out or put one in, or
  /// join it or part it; the others have it around them.
  final List<int> edits;

  /// The lines it answers for at each end ([PageBlock.reach]); none at an end
  /// it isn't in.
  final FileLines? wasLines;
  final FileLines? nowLines;

  /// Its own lines at the base, one that stands as it did, which [now] alone
  /// says; none for any other.
  final FileLines? stoodOn;

  /// The code block or the table it's drawn in, the same at both ends; none
  /// for any other.
  final int? card;

  /// What its gutter says of it; none for one that stands, nor under the
  /// first of several blocks gone, or new, together.
  final PageSign? sign;

  /// Whether it goes on what the part over it is a piece of, and whether the
  /// part under it goes on it: a list's items, a quote's blocks, a table's rows
  /// or a code block's lines, which stand closer than two blocks do.
  final bool joins;
  final bool joined;

  /// The one drawn as it is that it takes the place of ([like]).
  final PagePart? _like;

  /// What it's measured as: itself, or the one whose place it takes, so that how
  /// tall it stands is worked out once.
  PagePart get measured => _like ?? this;

  /// It, drawn as [other] is, which it takes the place of as the page is read
  /// again, wherever its lines went.
  PagePart like(PagePart other) => _with(like: other.measured);

  /// Whether it's drawn as [other] is, letter for letter, but for its number in
  /// a list: both as they stand.
  bool drawnAs(PagePart other) {
    if (identical(measured, other.measured)) return true;
    if (stands != PageStands.same || other.stands != PageStands.same) {
      return false;
    }
    if (joins != other.joins || joined != other.joined) return false;
    if (block._look != other.block._look ||
        block.begins != other.block.begins ||
        block._picture != other.block._picture ||
        block.words.length != other.block.words.length) {
      return false;
    }
    for (final (at, words) in block.words.indexed) {
      if (!words._drawnAs(other.block.words[at])) return false;
    }
    return true;
  }

  /// Whether it's drawn as [other] is, one it takes the place of ([like]) or that
  /// took its place, its number in a list too.
  bool isStill(PagePart other) =>
      identical(this, other) ||
      identical(measured, other.measured) &&
          block._number == other.block._number;

  /// The one it's drawn as.
  PageBlock get block => now ?? was!;

  /// The lines it answers for at [side].
  FileLines? linesAt(CodeSide side) =>
      side == CodeSide.head ? nowLines : wasLines;

  /// Its own lines at [side], none of the blank ones it answers for beside
  /// them; none at an end it isn't at.
  FileLines? ownAt(CodeSide side) =>
      side == CodeSide.head ? now?.lines : was?.lines ?? stoodOn;

  PagePart _with({
    List<int>? changes,
    List<int>? edits,
    PageSign? sign,
    bool? joins,
    bool? joined,
    PagePart? like,
    FileLines? wasLines,
    FileLines? nowLines,
  }) => PagePart(
    stands: stands,
    was: was,
    now: now,
    pieces: pieces,
    changes: changes ?? this.changes,
    edits: edits ?? this.edits,
    wasLines: wasLines ?? this.wasLines,
    nowLines: nowLines ?? this.nowLines,
    stoodOn: stoodOn,
    card: card,
    sign: sign ?? this.sign,
    joins: joins ?? this.joins,
    joined: joined ?? this.joined,
    like: like ?? _like,
  );

  /// It, answering too for the lines of what the page draws nothing of beside it:
  /// [was] at the base and [now] at the head, at the ends it's at.
  PagePart _answersFor({required FileLines? was, required FileLines now}) {
    FileLines? all(FileLines? its, FileLines? more) => its == null
        ? null
        : more == null
        ? its
        : (
            first: math.min(its.first, more.first),
            last: math.max(its.last, more.last),
          );
    return _with(wasLines: all(wasLines, was), nowLines: all(nowLines, now));
  }

  /// Whether [next], the part after it, goes on what it's a piece of.
  bool _goesOnIn(PagePart next) {
    final card = this.card;
    if (card != null || next.card != null) return card == next.card;
    final over = block;
    final under = next.block;
    if (over.written || under.written) return over.written == under.written;
    return switch ((
      over.block.within.firstOrNull,
      under.block.within.firstOrNull,
    )) {
      (final MarkdownItem a, final MarkdownItem b) => !a.isLoose && !b.isLoose,
      (final MarkdownQuote a, final MarkdownQuote b) => identical(a, b),
      _ => false,
    };
  }
}

/// What the gutter says of a changed block: some of it changed, or it went,
/// or it came.
enum PageSign {
  edited('±'),
  gone('−'),
  came('+');

  const PageSign(this.sign);

  final String sign;
}

/// A line of a change, as its page's reading takes it: its number at each end
/// it's at, and whether it's blank.
typedef PageLine = ({int? was, int? now, bool blank});

/// The lines of each of [file]'s changes, as [PageChange.read] takes them.
List<List<PageLine>> pageLinesOf(ReviewFile file) => [
  for (final change in file.changes)
    [
      for (final line in change.lines)
        (was: line.oldLine, now: line.newLine, blank: line.text.trim().isEmpty),
    ],
];

/// The lines of each of your changes that wait for Save in [edits], as
/// [PageChange.read] takes them of the text a save last wrote and yours.
List<List<PageLine>> pageLinesOfEdits(MarkdownEdits edits) {
  final changes = <List<PageLine>>[];
  // How much further down each text stands than the version.
  var was = 0, now = 0;
  for (final change in edits.changes) {
    final by = change.lines.length - change.span;
    if (!change.saved) {
      final old = edits.original.sublist(change.from - 1, change.to);
      final diff = diffOf(old, change.lines);
      changes.add([
        for (final at
            in diff?.deleted ?? [for (var at = 0; at < old.length; at++) at])
          (was: change.from + was + at, now: null, blank: _isBlank(old[at])),
        for (final at
            in diff?.inserted ??
                [for (var at = 0; at < change.lines.length; at++) at])
          (
            was: null,
            now: change.from + now + at,
            blank: _isBlank(change.lines[at]),
          ),
      ]);
    } else {
      was += by;
    }
    now += by;
  }
  return changes;
}

bool _isBlank(String line) => line.trim().isEmpty;

/// A Markdown file's page with its change in it.
final class PageChange {
  const PageChange._(this.parts, this.cards, this._boxAt);

  /// The page's parts, in order.
  final List<PagePart> parts;

  /// The parts of each code block and each table ([PagePart.card]).
  final Map<int, List<PagePart>> cards;

  /// The part each of the file's changes has its box on, by the change's place
  /// among them: the first it changes, or, one of blank lines alone, the one
  /// they're under; -1 for one on no part.
  final List<int> _boxAt;

  /// The boxes of the changes at [shown], those a review shows of the file, down
  /// the page: one for each, or for those that change one block between them,
  /// which you read, and mark, as one. A block that a change only has around it
  /// is its own change's.
  List<PageBox> boxesOf(Iterable<int> shown) {
    final boxes = <PageBox>[];
    for (final change in shown) {
      final at = _boxAt[change];
      if (at < 0) continue;
      var from = at, to = at + 1;
      while (from > 0 && parts[from - 1].changes.contains(change)) {
        from--;
      }
      while (to < parts.length && parts[to].changes.contains(change)) {
        to++;
      }
      if (boxes.lastOrNull case final last?) {
        if (at <= last.at || parts[at].edits.any(last.changes.contains)) {
          boxes.last = (
            from: last.from,
            at: last.at,
            to: math.max(last.to, to),
            changes: [...last.changes, change],
          );
          continue;
        }
        // What both have around them is the first's, up to the second's box.
        if (from < last.to) {
          from = math.min(last.to, at);
          to = math.max(last.to, to);
          boxes.last = (
            from: last.from,
            at: last.at,
            to: from,
            changes: last.changes,
          );
        }
      }
      boxes.add((from: from, at: at, to: to, changes: [change]));
    }
    return boxes;
  }

  /// The page of the file that reads [was] at its base and [now] at its head,
  /// none at an end it isn't at, its [changes]' lines as the review has them;
  /// an `.mdx`'s with [mdx]. Null for a file with nothing on its page, whose
  /// lines stand.
  ///
  /// A block its change's lines touch stands anew, and one that holds a line
  /// in common with it at the other end; any other stands as the head has it.
  /// Those touched between two that stand are at one place: of them, a block
  /// gone and one new are one block edited where they look alike and at least
  /// half the words of the longer stay, in the page's order; the rest stand
  /// the old over the new, by what they are.
  static PageChange? read({
    required String? was,
    required String? now,
    required List<List<PageLine>> changes,
    bool mdx = false,
  }) {
    final reading = _Reading(
      was == null ? const [] : pageBlocksOf(was, mdx: mdx),
      now == null ? const [] : pageBlocksOf(now, mdx: mdx),
      was: was == null ? 0 : fileLinesOf(was).length,
      now: now == null ? 0 : fileLinesOf(now).length,
      changes: changes,
    );
    return _of(reading);
  }

  /// The page of a file that reads [text], where it's read by itself, with nothing
  /// changed: each line of what a page can't draw is its own text there. Null for a
  /// file with nothing on its page.
  static PageChange? whole(String text, {bool mdx = false}) {
    final lines = fileLinesOf(text);
    final blocks = [
      for (final block in pageBlocksOf(text, mdx: mdx))
        block.written
            ? PageBlock(
                block.block,
                block.lines,
                block.reach,
                words: [
                  PageWords([LineRun(lines[block.lines.first - 1])]),
                ],
              )
            : block,
    ];
    return _of(
      _Reading(
        blocks,
        blocks,
        was: lines.length,
        now: lines.length,
        changes: const [],
      ),
    );
  }

  static PageChange? _of(_Reading reading) {
    final changes = reading.changes;
    final parts = reading.parts();
    if (parts.isEmpty) return null;
    final cards = <int, List<PagePart>>{};
    for (final part in parts) {
      if (part.card case final card?) (cards[card] ??= []).add(part);
    }
    return PageChange._(parts, cards, [
      for (var change = 0; change < changes.length; change++)
        _boxOf(parts, change),
    ]);
  }

  /// Where in [parts] the box of the change at [place] stands.
  static int _boxOf(List<PagePart> parts, int place) {
    int? held, under;
    for (final (at, part) in parts.indexed) {
      if (!part.changes.contains(place)) continue;
      held ??= at;
      if (!part.edits.contains(place)) continue;
      if (part.stands.changed) return at;
      under ??= at;
    }
    return under ?? held ?? -1;
  }
}

/// A box of a page's changes ([PageChange.boxesOf]): the [changes] it marks, by
/// their places among the file's; the part it stands on, [at]; and those they
/// stand as, with what's around them, [from] one up to another, [to].
typedef PageBox = ({int from, int at, int to, List<int> changes});

/// [text]'s blocks, each line of what a page can't draw one of its own, each
/// with the lines it answers for.
List<PageBlock> pageBlocksOf(String text, {bool mdx = false}) {
  final count = fileLinesOf(text).length;
  final found =
      <({MarkdownBlock block, FileLines lines, int from, int begins})>[];
  MarkdownCode? code;
  var stood = const <MarkdownHolder>[];
  for (final block in markdownBlocksOf(text, mdx: mdx)) {
    final lines = block.lines;
    final begins = block.within
        .where((holder) => !stood.any((each) => identical(each, holder)))
        .length;
    stood = block.within;
    if (block is MarkdownWritten) {
      for (var line = lines.first; line <= lines.last; line++) {
        found.add((
          block: block,
          lines: (first: line, last: line),
          from: line,
          begins: 0,
        ));
      }
      continue;
    }
    // An alert's marker over its first block is that block's, and a code
    // block's fence over its first line that line's.
    final from = switch (block) {
      MarkdownBlock(within: [MarkdownQuote(alert: _?, :final lines), ...])
          when begins == block.within.length =>
        lines.first,
      MarkdownCodeLine(code: final its) when !identical(its, code) =>
        its.lines.first,
      _ => lines.first,
    };
    code = block is MarkdownCodeLine ? block.code : null;
    found.add((block: block, lines: lines, from: from, begins: begins));
  }
  return [
    for (final (at, (:block, :lines, :from, :begins)) in found.indexed)
      PageBlock(block, lines, (
        first: at == 0 ? 1 : from,
        last: at + 1 < found.length
            ? math.max(lines.last, found[at + 1].from - 1)
            : math.max(lines.last, count),
      ), begins: begins),
  ];
}

/// The words of a block of a Markdown file's page as Find looks in them, one for
/// each cell of a table's row: the block's first line; what it [reads] as on the
/// page, on one line, none of its marks in it, an alert's name before its words;
/// the same in [small] letters; whether it's drawn in the code's type, as a
/// code block's line, or one a page can't draw, is; and whether it [defines] a
/// link, which the page draws only where it changed ([PageBlock.defines]).
typedef PageRow = ({
  int line,
  String reads,
  String small,
  bool code,
  bool defines,
});

/// What the page of [text], a Markdown file's, reads as, down it.
List<PageRow> pageRowsOf(String text, {bool mdx = false}) {
  final lines = fileLinesOf(text);
  PageRow row(PageBlock block, String reads) => (
    line: block.lines.first,
    reads: reads,
    small: reads.toLowerCase(),
    code: block.written || block.block is MarkdownCodeLine,
    defines: block.defines,
  );
  return [
    for (final block in pageBlocksOf(text, mdx: mdx))
      if (block.written)
        row(block, lines[block.lines.first - 1])
      else
        for (final words in block.words)
          row(
            block,
            [?block.alert?.label, words.text.replaceAll('\n', ' ')].join(' '),
          ),
  ];
}

/// A row of a page that holds words looked for, and where they start in it.
typedef PageFound = ({PageRow row, int start});

/// Those of [rows] that hold [words], in small or capital letters: one for each
/// block, its first; of what defines a link, those on lines that [came].
List<PageFound> foundIn(
  List<PageRow> rows,
  String words, {
  Set<int> came = const {},
}) {
  final wanted = words.toLowerCase();
  final found = <PageFound>[];
  if (wanted.isEmpty) return found;
  for (final row in rows) {
    if (found.lastOrNull?.row.line == row.line) continue;
    if (row.defines && !came.contains(row.line)) continue;
    final start = row.small.indexOf(wanted);
    if (start >= 0) found.add((row: row, start: start));
  }
  return found;
}

/// The line of [text], a Markdown file's, whose heading a link names by [anchor],
/// as GitHub makes one of its words, in small or capital letters; null for none.
/// With [now], what the file reads since, where that heading stands there: on its
/// own line, wherever it moved; or, it rewritten, on the first heading written in
/// its place, else on the place itself.
int? headingLineIn(
  String text,
  String anchor, {
  bool mdx = false,
  String? now,
}) {
  final wanted = anchor.toLowerCase();
  final line = _headingsOf(text, mdx: mdx)
      .where((heading) => heading.anchor.toLowerCase() == wanted)
      .firstOrNull
      ?.lines
      .first;
  if (line == null || now == null || now == text) return line;
  final place = _placeOf(line, fileLinesOf(text), fileLinesOf(now));
  if (place.first >= place.last) return place.first;
  return _headingsOf(now, mdx: mdx)
          .map((heading) => heading.lines.first)
          .where((line) => line >= place.first && line <= place.last)
          .firstOrNull ??
      place.first;
}

Iterable<MarkdownHeading> _headingsOf(String text, {required bool mdx}) =>
    markdownBlocksOf(text, mdx: mdx).whereType<MarkdownHeading>();

/// The lines of [to] that stand where [line] of [from] did: its own; or, it
/// rewritten, all that was written in place of it and of the lines rewritten
/// with it; or, nothing written there, the one over it.
FileLines _placeOf(int line, List<String> from, List<String> to) {
  final diff = diffOf(from, to);
  if (diff == null) {
    final kept = math.min(line, to.length);
    return (first: kept, last: kept);
  }
  final deleted = diff.deleted.toSet();
  final inserted = diff.inserted.toSet();
  // How many of [to]'s lines stand over the line come to.
  var over = 0;
  for (var at = 0; at < line - 1; at++) {
    if (deleted.contains(at)) continue;
    while (inserted.contains(over)) {
      over++;
    }
    over++;
  }
  var past = over;
  while (inserted.contains(past)) {
    past++;
  }
  if (!deleted.contains(line - 1)) return (first: past + 1, last: past + 1);
  return past > over
      ? (first: over + 1, last: past)
      : (first: math.max(1, over), last: math.max(1, over));
}

/// A file's two ends as its change has them, being read into its page.
final class _Reading {
  _Reading(
    this._olds,
    this._news, {
    required int was,
    required int now,
    required this.changes,
  }) : _nowOf = List.filled(was + 2, null),
       _wasOf = List.filled(now + 2, null),
       _stood = List.filled(was + 2, 0) {
    _match(was, now);
    _touch();
    _pairCards();
  }

  final List<PageBlock> _olds;
  final List<PageBlock> _news;
  final List<List<PageLine>> changes;

  /// Where each line of one end stands at the other, by its number; none for
  /// one the change removes, or adds.
  final List<int?> _nowOf;
  final List<int?> _wasOf;

  /// Where each line of the base stands among the head's: at twice its own
  /// number there, or, gone, right before twice the next one's.
  final List<int> _stood;

  /// Which change each line of each end is in, or around.
  late final List<int?> _changeOfWas = List.filled(_nowOf.length, null);
  late final List<int?> _changeOfNow = List.filled(_wasOf.length, null);

  /// The lines its change removes, and adds, that aren't blank; and before
  /// which of the other end's lines each stood.
  final _went = <int>{};
  final _came = <int>{};
  final _wentBefore = <int>{};
  final _cameBefore = <int>{};

  /// The blocks its change touches, at each end.
  late final _oldTouched = List.filled(_olds.length, false);
  late final _newTouched = List.filled(_news.length, false);

  /// Each code block's and each table's number, the same at both ends.
  final _cards = Map<Object, int>.identity();
  var _numbered = 0;

  void _match(int was, int now) {
    var down = 1;
    var up = 1;
    void same({required int to, required bool atHead}) {
      while ((atHead ? up : down) < to && down <= was && up <= now) {
        _nowOf[down] = up;
        _wasOf[up] = down;
        _stood[down] = 2 * up;
        down++;
        up++;
      }
    }

    for (final (at, change) in changes.indexed) {
      for (final (was: old, now: fresh, :blank) in change) {
        if (old != null && old <= was) _changeOfWas[old] = at;
        if (fresh != null && fresh <= now) _changeOfNow[fresh] = at;
        if (old != null && fresh == null) {
          same(to: old, atHead: false);
          if (old != down || old > was) continue;
          _stood[old] = 2 * up - 1;
          if (!blank) {
            _went.add(old);
            _wentBefore.add(up);
          }
          down++;
        } else if (fresh != null && old == null) {
          same(to: fresh, atHead: true);
          if (fresh != up || fresh > now) continue;
          if (!blank) {
            _came.add(fresh);
            _cameBefore.add(down);
          }
          up++;
        }
      }
    }
    same(to: was + 1, atHead: false);
  }

  /// A block is touched by a line of its reach that went or came, by one gone
  /// from inside it or come into it, by a blank line alone where that parted it
  /// from what it was one with, or joined them, and by a touched block at the
  /// other end that shares a line with it.
  void _touch() {
    bool any(Set<int> lines, FileLines among) {
      for (var line = among.first; line <= among.last; line++) {
        if (lines.contains(line)) return true;
      }
      return false;
    }

    final from = <(bool, int)>[];
    void touch({required bool old, required int at}) {
      final touched = old ? _oldTouched : _newTouched;
      if (touched[at]) return;
      touched[at] = true;
      from.add((old, at));
    }

    for (final (old, blocks, lines, inside) in [
      (true, _olds, _went, _cameBefore),
      (false, _news, _came, _wentBefore),
    ]) {
      if (lines.isEmpty && inside.isEmpty) continue;
      for (final (at, block) in blocks.indexed) {
        final (:first, :last) = block.lines;
        if (any(lines, block.reach) ||
            (last > first && any(inside, (first: first + 1, last: last)))) {
          touch(old: old, at: at);
        }
      }
    }
    for (final old in [true, false]) {
      for (final (at, block) in (old ? _olds : _news).indexed) {
        if (block.lines.last == block.lines.first) continue;
        if (_shares(block, old: old).toSet().length > 1) {
          touch(old: old, at: at);
        }
      }
    }
    while (from.isNotEmpty) {
      final (old, at) = from.removeLast();
      for (final other in _shares((old ? _olds : _news)[at], old: old)) {
        touch(old: !old, at: other);
      }
    }
  }

  /// The blocks at the other end that hold a line of [block], one of the base's
  /// for [old], by their places there: one for each line they share.
  Iterable<int> _shares(PageBlock block, {required bool old}) sync* {
    final across = old ? _nowOf : _wasOf;
    final others = old ? _news : _olds;
    for (var line = block.lines.first; line <= block.lines.last; line++) {
      final there = line < across.length ? across[line] : null;
      if (there == null) continue;
      final other = _holding(others, there);
      if (other == null) continue;
      final its = others[other].lines;
      if (there >= its.first && there <= its.last) yield other;
    }
  }

  /// The block of [blocks] that answers for [line].
  static int? _holding(List<PageBlock> blocks, int line) {
    var low = 0;
    var high = blocks.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (blocks[middle].reach.first <= line) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low == 0 ? null : low - 1;
  }

  /// A code block and a table are the same at both ends where a line of them
  /// stands at both, a fence among them.
  void _pairCards() {
    for (final block in _news) {
      if (block._card case final card?) _cards[card] ??= _numbered++;
    }
    for (final block in _olds) {
      final card = block._card;
      if (card == null) continue;
      final (:first, :last) = switch (block.block) {
        MarkdownCodeLine(:final code) => code.lines,
        MarkdownRow(:final table) => table.lines,
        _ => block.lines,
      };
      if (_cards.containsKey(card)) continue;
      for (var line = first; line <= last; line++) {
        final there = line < _nowOf.length ? _nowOf[line] : null;
        if (there == null) continue;
        final other = _holding(_news, there);
        final its = other == null ? null : _news[other]._card;
        if (its != null && its.runtimeType == card.runtimeType) {
          _cards[card] = _cards[its]!;
          break;
        }
      }
      _cards[card] ??= _numbered++;
    }
  }

  List<PagePart> parts() {
    final parts = <PagePart>[];
    final olds = <PageBlock>[];
    final news = <PageBlock>[];
    void place() {
      parts.addAll(_placed(olds, news));
      olds.clear();
      news.clear();
    }

    // One place is one change's: two that meet between no block that stands
    // are two places.
    int? placed;
    void touched(List<PageBlock> blocks, PageBlock block, List<int?> changeOf) {
      int? change;
      for (var line = block.lines.first; line <= block.lines.last; line++) {
        change ??= line < changeOf.length ? changeOf[line] : null;
      }
      if (change != placed && olds.length + news.length > 0) place();
      placed = change;
      blocks.add(block);
    }

    // The part over what the page draws nothing of answers for its lines, as it does
    // for the blank ones under it; at the page's top, the part under it.
    final atTop = <PageBlock>[];
    void answers(int part, PageBlock block) => parts[part] = parts[part]
        ._answersFor(was: _across(block.reach), now: block.reach);
    void unseen(PageBlock block) {
      final over = parts.lastIndexWhere((part) => part.now != null);
      over < 0 ? atTop.add(block) : answers(over, block);
    }

    var at = 0;
    // Those gone, or edited, that stood before line [to] of the head.
    void before(int to) {
      while (at < _olds.length && _stood[_olds[at].lines.first] < 2 * to) {
        if (_oldTouched[at]) touched(olds, _olds[at], _changeOfWas);
        at++;
      }
    }

    for (final (index, block) in _news.indexed) {
      before(block.lines.first);
      if (_newTouched[index]) {
        touched(news, block, _changeOfNow);
        continue;
      }
      place();
      block.defines ? unseen(block) : parts.add(_same(block));
    }
    before(_wasOf.length + _nowOf.length);
    place();
    final first = parts.indexWhere((part) => part.now != null);
    if (first >= 0) {
      for (final block in atTop) {
        answers(first, block);
      }
    }
    return joinedParts(_signed(_held(parts)));
  }

  PagePart _same(PageBlock block) => PagePart(
    stands: PageStands.same,
    now: block,
    nowLines: block.reach,
    wasLines: _across(block.reach),
    stoodOn: _across(block.lines),
    card: _cards[block._card],
  );

  PagePart _gone(PageBlock block, {int? card}) => PagePart(
    stands: PageStands.gone,
    was: block,
    wasLines: block.reach,
    card: card ?? _cards[block._card],
  );

  PagePart _new(PageBlock block) => PagePart(
    stands: PageStands.came,
    now: block,
    nowLines: block.reach,
    card: _cards[block._card],
  );

  /// Where the head's [lines] stand at the base, as far as they do.
  FileLines? _across(FileLines lines) {
    int? first;
    int? last;
    for (var line = lines.first; line <= lines.last; line++) {
      final there = line < _wasOf.length ? _wasOf[line] : null;
      if (there == null) continue;
      first ??= there;
      last = there;
    }
    return first == null ? null : (first: first, last: last!);
  }

  /// The parts [olds] and [news], all those touched at one place, stand as.
  List<PagePart> _placed(List<PageBlock> olds, List<PageBlock> news) {
    if (olds.isEmpty && news.isEmpty) return const [];
    final parts = <PagePart>[];
    var old = 0;
    var fresh = 0;
    for (final (o, n, pieces) in _pairs(olds, news)) {
      parts
        ..addAll(_rewritten(olds.sublist(old, o), news.sublist(fresh, n)))
        ..add(
          PagePart(
            stands: PageStands.edited,
            was: olds[o],
            now: news[n],
            pieces: pieces,
            wasLines: olds[o].reach,
            nowLines: news[n].reach,
            card: _cards[news[n]._card],
          ),
        );
      old = o + 1;
      fresh = n + 1;
    }
    return parts..addAll(_rewritten(olds.sublist(old), news.sublist(fresh)));
  }

  /// [olds] over [news], none of them one block edited: what's of one kind
  /// stands together, a list over a list, in the page's order.
  Iterable<PagePart> _rewritten(
    List<PageBlock> olds,
    List<PageBlock> news,
  ) sync* {
    final gone = _groupsOf(olds);
    final came = _groupsOf(news);
    var old = 0;
    var fresh = 0;
    for (final (o, n) in _alike(gone, came)) {
      for (; old < o; old++) {
        yield* gone[old].map(_gone);
      }
      for (; fresh < n; fresh++) {
        yield* came[fresh].map(_new);
      }
      // A code block and a table rewritten whole are one still.
      final card = _cards[came[n].first._card];
      yield* gone[old++].map((block) => _gone(block, card: card));
      yield* came[fresh++].map(_new);
    }
    for (; old < gone.length; old++) {
      yield* gone[old].map(_gone);
    }
    for (; fresh < came.length; fresh++) {
      yield* came[fresh].map(_new);
    }
  }

  static List<List<PageBlock>> _groupsOf(List<PageBlock> blocks) {
    final groups = <List<PageBlock>>[];
    Object? of;
    for (final block in blocks) {
      if (groups.isNotEmpty && identical(of, block._of)) {
        groups.last.add(block);
      } else {
        groups.add([block]);
      }
      of = block._of;
    }
    return groups;
  }

  /// Which of [gone] and [came] are of one kind, in order: as many as can be.
  static List<(int, int)> _alike(
    List<List<PageBlock>> gone,
    List<List<PageBlock>> came,
  ) => _inOrder([
    for (final (o, old) in gone.indexed)
      for (
        var n = math.max(0, o - _beside);
        n < math.min(came.length, o + _beside + 1);
        n++
      )
        if (old.first._kind == came[n].first._kind) (o, n, 1),
  ]);

  /// The blocks of [olds] and [news] that are one block edited, in order,
  /// each with its words.
  List<(int, int, List<List<PagePiece>>)> _pairs(
    List<PageBlock> olds,
    List<PageBlock> news,
  ) {
    final near = <(int, int, int)>[];
    for (final (o, old) in olds.indexed) {
      if (old.written) continue;
      final to = math.min(news.length, o + _beside + 1);
      for (var n = math.max(0, o - _beside); n < to; n++) {
        final stay = _stayingAtMost(old, news[n]);
        if (stay != null) near.add((o, n, stay));
      }
    }
    return [
      for (final (o, n) in _inOrder(near))
        if (_edited(olds[o], news[n]) case final pieces?) (o, n, pieces),
    ];
  }

  /// How far from its own place among those touched a block is looked for:
  /// past it, one moved that far stands gone here and new there.
  static const _beside = 48;

  /// How many words of [old] and [fresh] can stay, counted without their
  /// order; null where they're too few, or the two look unlike, to be one
  /// block.
  static int? _stayingAtMost(PageBlock old, PageBlock fresh) {
    if (old._look != fresh._look) return null;
    if (old.words.length != fresh.words.length) return null;
    final longer = math.max(old._count, fresh._count);
    if (2 * math.min(old._count, fresh._count) < longer) return null;
    var stay = 0;
    for (final (at, words) in old.words.indexed) {
      final others = fresh.words[at]._counts;
      for (final MapEntry(key: word, value: count) in words._counts.entries) {
        stay += math.min(count, others[word] ?? 0);
      }
    }
    return 2 * stay < longer ? null : stay + 1;
  }

  /// [old] and [fresh] as one block edited; null where fewer than half the
  /// words of the longer stay in their order.
  static List<List<PagePiece>>? _edited(PageBlock old, PageBlock fresh) {
    final pieces = <List<PagePiece>>[];
    var stay = 0;
    for (final (at, words) in old.words.indexed) {
      final edits = _Edits.of(words, fresh.words[at]);
      if (edits == null) return null;
      stay += edits.stay;
      pieces.add(edits.pieces());
    }
    return 2 * stay < math.max(old._count, fresh._count) ? null : pieces;
  }

  /// The pairs of [near], each a place among those gone, one among those new
  /// and what it weighs, that weigh the most together in one order.
  static List<(int, int)> _inOrder(List<(int, int, int)> near) {
    if (near.isEmpty) return const [];
    var most = 0;
    for (final (_, n, _) in near) {
      most = math.max(most, n + 1);
    }
    // The heaviest chain that ends before each new one, kept as a tree of
    // the best up to it.
    final best = List<({int weight, int at})>.filled(most + 1, (
      weight: 0,
      at: -1,
    ));
    ({int weight, int at}) before(int n) {
      var found = (weight: 0, at: -1);
      for (var at = n; at > 0; at -= at & -at) {
        if (best[at].weight > found.weight) found = best[at];
      }
      return found;
    }

    final chained = <int>[];
    final waiting = <(int, ({int weight, int at}))>[];
    void enter() {
      for (final (n, chain) in waiting) {
        for (var at = n + 1; at <= most; at += at & -at) {
          if (chain.weight > best[at].weight) best[at] = chain;
        }
      }
      waiting.clear();
    }

    var last = (weight: 0, at: -1);
    for (final (index, (o, n, weight)) in near.indexed) {
      if (index > 0 && near[index - 1].$1 != o) enter();
      final under = before(n);
      chained.add(under.at);
      final chain = (weight: under.weight + weight, at: index);
      waiting.add((n, chain));
      if (chain.weight > last.weight) last = chain;
    }
    final order = <(int, int)>[];
    for (var at = last.at; at >= 0; at = chained[at]) {
      order.add((near[at].$1, near[at].$2));
    }
    return order.reversed.toList();
  }

  /// [parts], each told which changes hold it: those whose lines, and the
  /// lines around them, it stands on; and, for a change that stands on none,
  /// as one of blank lines alone, the part that answers for its first; and
  /// which of them edit it ([PagePart.edits]).
  List<PagePart> _held(List<PagePart> parts) {
    FileLines? spans(Iterable<int?> lines) {
      int? first;
      int? last;
      for (final line in lines) {
        if (line == null) continue;
        first = math.min(first ?? line, line);
        last = math.max(last ?? line, line);
      }
      return first == null ? null : (first: first, last: last!);
    }

    bool meet(FileLines? a, FileLines? b) =>
        a != null && b != null && a.first <= b.last && b.first <= a.last;
    final editsOf = _editsOf();
    final edits = [
      for (final part in parts) {...?editsOf[part.was], ...?editsOf[part.now]},
    ];
    final held = [
      for (final its in edits) {...its},
    ];
    for (final (at, lines) in changes.indexed) {
      final was = spans(lines.map((line) => line.was));
      final now = spans(lines.map((line) => line.now));
      var found = false;
      for (final (index, part) in parts.indexed) {
        if (meet(part.now?.lines, now) ||
            (part.now == null && meet(part.was?.lines, was))) {
          held[index].add(at);
          found = true;
        }
      }
      if (found) continue;
      final index = parts.indexWhere(
        (part) => meet(part.nowLines, now) || meet(part.wasLines, was),
      );
      if (index >= 0) held[index].add(at);
    }
    return [
      for (final (index, part) in parts.indexed)
        held[index].isEmpty
            ? part
            : part._with(
                changes: [...held[index]]..sort(),
                edits: [...edits[index]]..sort(),
              ),
    ];
  }

  /// Which changes edit each block of either end, by their places: those that
  /// take a line it answers for out, or put one in, and those that do to one it
  /// shares a line with at the other end, and on from that one: a blank line
  /// gone makes one paragraph of two, and edits all three.
  Map<PageBlock, Set<int>> _editsOf() {
    final direct = <(bool, int), Set<int>>{};
    void add(List<PageBlock> blocks, int line, int change) {
      if (_holding(blocks, line) case final at?) {
        (direct[(identical(blocks, _olds), at)] ??= {}).add(change);
      }
    }

    for (final (at, change) in changes.indexed) {
      for (final line in change) {
        if ((line.was, line.now) case (final went?, null)) add(_olds, went, at);
        if ((line.was, line.now) case (null, final came?)) add(_news, came, at);
      }
    }
    final edits = Map<PageBlock, Set<int>>.identity();
    final seen = <(bool, int)>{};
    for (final start in direct.keys) {
      if (!seen.add(start)) continue;
      final joined = [start];
      for (var next = 0; next < joined.length; next++) {
        final (old, at) = joined[next];
        for (final other in _shares((old ? _olds : _news)[at], old: old)) {
          if (seen.add((!old, other))) joined.add((!old, other));
        }
      }
      final its = {for (final each in joined) ...?direct[each]};
      for (final (old, at) in joined) {
        edits[(old ? _olds : _news)[at]] = its;
      }
    }
    return edits;
  }

  /// [parts], each telling its sign: one edited its own; those gone together,
  /// and those new, of one list, quote, table or code block, one between
  /// them; a code block's or a table's whose lines went and came at one
  /// place, one for both.
  static List<PagePart> _signed(List<PagePart> parts) {
    final signed = [...parts];
    var at = 0;
    while (at < parts.length) {
      final first = parts[at];
      if (first.stands == PageStands.edited) {
        signed[at++] = first._with(sign: PageSign.edited);
        continue;
      }
      if (!first.stands.changed) {
        at++;
        continue;
      }
      final from = at;
      var both = false;
      bool goesOn(PagePart part) {
        if (part.card != null && part.card == first.card) {
          return part.stands == PageStands.gone ||
              part.stands == PageStands.came;
        }
        return part.stands == first.stands &&
            identical(part.block._of, first.block._of);
      }

      while (at < parts.length && goesOn(parts[at])) {
        both = both || parts[at].stands != first.stands;
        at++;
      }
      signed[from] = first._with(
        sign: both
            ? PageSign.edited
            : first.stands == PageStands.gone
            ? PageSign.gone
            : PageSign.came,
      );
    }
    return signed;
  }
}

/// [parts], each told what it goes on with ([PagePart.joins]): of some read apart
/// from the others, the first and the last by what they're told, [joins] and
/// [joined].
List<PagePart> joinedParts(
  List<PagePart> parts, {
  bool joins = false,
  bool joined = false,
}) => [
  for (final (at, part) in parts.indexed)
    part._with(
      joins: at == 0 ? joins : parts[at - 1]._goesOnIn(part),
      joined: at + 1 == parts.length ? joined : part._goesOnIn(parts[at + 1]),
    ),
];

/// The edits that make [now] of [was], some words of a block: those the code's
/// reading of a change's words finds ([wordEditsOf]), and each word that stays
/// but is drawn otherwise, as one made bold.
final class _Edits {
  _Edits._(
    this.was,
    this.now,
    this._found,
    this._addresses,
    this._renamed,
    this.stay,
  );

  static _Edits? of(PageWords was, PageWords now) {
    final gone = <int>{};
    final came = <int>{};
    for (final edit in wordEditsOf([
      (side: EditSide.removed, text: was.text),
      (side: EditSide.added, text: now.text),
    ])) {
      // Past the diff's reach, which of its words stay isn't known.
      if (edit.whole && edit.removed.isNotEmpty && edit.added.isNotEmpty) {
        return null;
      }
      gone.addAll(edit.removed.map((word) => word.start));
      came.addAll(edit.added.map((word) => word.start));
    }
    final olds = was._words;
    final news = now._words;
    final found = <_Edit>[];
    final addresses = <int, ({String? was, String? now})>{};
    final renamed = <({LineRun was, LineRun now})>[];
    void renames(LineRun? old, LineRun? its) {
      if (old?.marks.picture == null || its?.marks.picture == null) return;
      if (old!.words == its!.words) return;
      if (renamed.any(
        (each) => identical(each.was, old) || identical(each.now, its),
      )) {
        return;
      }
      renamed.add((was: old, now: its));
    }

    var stay = 0;
    var x = 0;
    var y = 0;
    void edit(int fromX, int fromY) {
      // Nearer than two words apart, two edits read as one: a word alone
      // between them would stand among what went as if it stayed.
      if (found.lastOrNull case final last? when fromX - last.toX <= 1) {
        found.last = (fromX: last.fromX, toX: x, fromY: last.fromY, toY: y);
      } else {
        found.add((fromX: fromX, toX: x, fromY: fromY, toY: y));
      }
    }

    while (x < olds.length || y < news.length) {
      final fromX = x;
      final fromY = y;
      while (x < olds.length && gone.contains(olds[x].start)) {
        x++;
      }
      while (y < news.length && came.contains(news[y].start)) {
        y++;
      }
      if (x > fromX || y > fromY) {
        edit(fromX, fromY);
        continue;
      }
      if (x == olds.length || y == news.length) return null;
      final before = was._marksAt(olds[x].start);
      final after = now._marksAt(news[y].start);
      stay++;
      x++;
      y++;
      if (!before.drawsAs(after)) {
        edit(fromX, fromY);
      } else if (before.picture != after.picture &&
          was._wordsAt(olds[x - 1].start) == now._wordsAt(news[y - 1].start)) {
        // A picture's name that stays as its address changes. One named by its
        // file, or that stands as its address, says so in its words.
        addresses[y - 1] = (was: before.picture, now: after.picture);
      } else if (before.link != after.link) {
        addresses[y - 1] = (was: before.link, now: after.link);
      }
      renames(was._runAt(olds[x - 1].start), now._runAt(news[y - 1].start));
    }
    // One whose words are all others now is the same while its address is.
    for (final (:fromX, :toX, :fromY, :toY) in found) {
      for (final old in {
        for (final word in olds.getRange(fromX, toX)) was._runAt(word.start),
      }) {
        for (final its in {
          for (final word in news.getRange(fromY, toY)) now._runAt(word.start),
        }) {
          if (old?.marks.picture == its?.marks.picture) renames(old, its);
        }
      }
    }
    return _Edits._(was, now, found, addresses, renamed, stay);
  }

  final PageWords was;
  final PageWords now;

  /// How many of its words stay.
  final int stay;

  /// Its edits by its words' places, in order.
  final List<_Edit> _found;

  /// The words that stay in a link, or that stand for a picture, whose address
  /// went, came or changed, by their places in [now].
  final Map<int, ({String? was, String? now})> _addresses;

  /// The pictures that stay as some of the words that name them change, or all of
  /// them do.
  final List<({LineRun was, LineRun now})> _renamed;

  static bool _space(String text, int at) =>
      at >= 0 && at < text.length && text[at].trim().isEmpty;

  /// [now]'s words with what went before what came, each edit a run of words
  /// with the spaces between them, and a link's address that changed after
  /// the link's words. A picture whose own words changed stands after them, for
  /// they say what did: as a room that has its marks, or, its address another one
  /// too, as the old address and the new, each with its own.
  List<PagePiece> pieces() {
    final pieces = <PagePiece>[];
    final olds = was._words;
    final news = now._words;
    final to = now.text;
    var drawn = 0;
    void gap() =>
        pieces.add((word: PageWord.stays, run: const LineRun(' '), at: null));
    // The words that stay up to [end], each link's address that changed
    // after the last of its words.
    void stays(int end) {
      for (final MapEntry(key: word, value: address) in _addresses.entries) {
        final last = news[word].end;
        if (last <= drawn || last > end) continue;
        if (_addresses[word + 1] == address) continue;
        pieces.addAll(now._pieces(PageWord.stays, drawn, last));
        drawn = last;
        for (final (word, words) in [
          (PageWord.addressWent, address.was),
          (PageWord.addressCame, address.now),
        ]) {
          if (words == null) continue;
          gap();
          pieces.add((word: word, run: LineRun(words), at: null));
        }
      }
      pieces.addAll(now._pieces(PageWord.stays, drawn, end));
      drawn = end;
    }

    for (final (:fromX, :toX, :fromY, :toY) in _found) {
      final comes = toY > fromY;
      final at = fromY < news.length ? news[fromY].start : to.length;
      stays(at);
      if (toX > fromX) {
        final first = olds[fromX].start;
        final last = olds[toX - 1].end;
        if (at > 0 && !_space(to, at - 1) && _space(was.text, first - 1)) {
          gap();
        }
        pieces.addAll(was._pieces(PageWord.went, first, last));
        if (comes
            ? _apart(was.text[last - 1], to[at])
            : _space(was.text, last) && at < to.length && !_space(to, at)) {
          gap();
        }
      }
      if (comes) {
        final end = news[toY - 1].end;
        pieces.addAll(now._pieces(PageWord.came, at, end));
        drawn = end;
      }
    }
    stays(to.length);
    for (final (was: LineRun(marks: old), now: LineRun(marks: its))
        in _renamed) {
      final last = pieces.lastIndexWhere(
        (piece) =>
            identical(piece.run.marks, old) || identical(piece.run.marks, its),
      );
      pieces.insertAll(last + 1, [
        for (final (word, run) in [
          if (old.picture == its.picture)
            (PageWord.stays, LineRun(' ', its))
          else ...[
            (PageWord.addressWent, LineRun(old.picture!, old)),
            (PageWord.addressCame, LineRun(its.picture!, its)),
          ],
        ]) ...[
          (word: PageWord.stays, run: const LineRun(' '), at: null),
          (word: word, run: run, at: null),
        ],
      ]);
    }
    return pieces;
  }

  /// Whether what went, ending in [last], and what came, starting with
  /// [first], would read as one word side by side.
  static bool _apart(String last, String first) =>
      _wordly.hasMatch(last) && _wordly.hasMatch(first);

  static final _wordly = RegExp(r'[\p{L}\p{N}_$]', unicode: true);
}

/// An edit by the places of its words: from one up to another, of those that
/// went and of those that came.
typedef _Edit = ({int fromX, int toX, int fromY, int toY});
