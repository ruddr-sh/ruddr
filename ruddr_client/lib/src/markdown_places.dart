part of '../markdown_file.dart';

/// Where the words of a block stand in its file, letter by letter (A757;
/// docs.md, *You type into the page*): a caret in the words has a place in the
/// file, and one in the file a place in the words. Its letters are those the
/// block is drawn with ([wordRunsOf]), a mark none of them. A line break of the
/// file is the one space it's drawn as, and what's written long, as `&amp;` or
/// `\*`, the letter it makes.
///
/// Plain data, as its block is.
final class MarkdownPlaces {
  const MarkdownPlaces._(this._spans, this.start);

  /// Its letters, those that stand one after another in the file as they're
  /// drawn in one span, and each letter written long in one of its own.
  final List<_Span> _spans;

  /// Where its words start in the file, its first mark before them; where they
  /// would, for a block with none.
  final int start;

  /// How many letters it has.
  int get length => switch (_spans.lastOrNull) {
    final last? => last.at + last.letters,
    null => 0,
  };

  /// Where a caret before the letter [at] stands in the file: right after the
  /// letter before it, so that what's typed there goes on as that one is
  /// drawn, or with [onto] right before the letter it's at, past the marks
  /// between the two.
  int fileAt(int at, {bool onto = false}) {
    if (_spans.isEmpty) return start;
    if (at >= length) return _spans.last.to;
    if (at > 0 && !onto) return _letter(at - 1).to;
    return _letter(at).from;
  }

  /// What the letters from [first] up to [end] take of the file, with no mark
  /// around them.
  ({int from, int to}) rangeOf(int first, int end) => first >= end
      ? (from: fileAt(first), to: fileAt(first))
      : (from: fileAt(first, onto: true), to: fileAt(end));

  /// Which letter a caret at [offset] of the file stands before: the next one,
  /// where it stands in a mark or in a letter written long.
  int drawnAt(int offset) {
    for (final span in _spans) {
      if (offset <= span.from) return span.at;
      if (offset < span.to) {
        return span.isWritten ? span.at + offset - span.from : span.at;
      }
    }
    return length;
  }

  ({int from, int to}) _letter(int at) {
    final span = _spans.lastWhere((span) => span.at <= at);
    if (!span.isWritten) return (from: span.from, to: span.to);
    final from = span.from + at - span.at;
    return (from: from, to: from + 1);
  }
}

/// Some letters of a block, from its letter [at]: as they're written in the file
/// from [from] up to [to], or, not [isWritten] so, what all of that makes, as a
/// sign written by its name or a picture's.
final class _Span {
  _Span.written(this.at, this.from, this.letters)
    : isWritten = true,
      to = from + letters;
  _Span.one(this.at, this.from, this.to, {this.letters = 1})
    : isWritten = false;

  final int at;
  final int from;
  final bool isWritten;
  int to;
  int letters;
}

/// Some words a parse read, from [from] up to [to] of what it was given, and
/// the [text] it made of them: the same, letter by letter, where it's as long,
/// but for one that [isOne].
final class _Piece {
  _Piece(this.from, this.to, this.text);

  int from;
  int to;
  String text;

  /// Whether it's one thing, however long each is: all it was read from makes
  /// each of its letters.
  bool isOne = false;

  bool get isWritten => !isOne && text.length == to - from;
}

/// A parse that keeps what each block's words were read from.
final class _Document extends md.Document {
  _Document({
    super.encodeHtml,
    super.withDefaultBlockSyntaxes,
    super.blockSyntaxes,
    super.inlineSyntaxes,
    super.extensionSet,
  });

  /// What each block's words, or a cell's, were given as, and the pieces read
  /// from it, by the first of their nodes.
  final read = Map<md.Node, ({String text, List<_Piece> pieces})>.identity();

  @override
  List<md.Node> parseInline(String text) {
    final parser = _WordsParser(text, this);
    final nodes = parser.parse();
    if (nodes.firstOrNull case final first?) {
      read[first] = (text: text, pieces: parser.pieces);
    }
    return nodes;
  }
}

/// The package's own parser of a block's words, keeping the [pieces] it reads,
/// in their order.
///
/// It adds each piece one of two ways: what no syntax reads as it is
/// ([writeText]), and what one makes ([addNode]), which ends where the parser
/// goes on from. A mark is a piece too, as written, until it's found to be one:
/// its syntax then takes it away ([_Marks], [_Bracket]).
final class _WordsParser extends md.InlineParser {
  _WordsParser(super.source, super.document) {
    for (final (at, syntax) in syntaxes.indexed) {
      syntaxes[at] = switch (syntax) {
        md.EmphasisSyntax(allowIntraWord: true) => _star,
        md.EmphasisSyntax() => _underscore,
        md.StrikethroughSyntax() => _strike,
        md.ImageSyntax() => _image,
        md.LinkSyntax() => _link,
        _ => syntax,
      };
    }
  }

  static final _star = _Star();
  static final _underscore = _Underscore();
  static final _strike = _Strike();
  static final _image = _Image();
  static final _link = _Link();

  final pieces = <_Piece>[];

  /// The piece whose end the parser has yet to reach, and its node.
  (_Piece, md.Node)? _open;

  /// The mark that comes with the next node, and each one's piece.
  md.Delimiter? _next;
  final _marks = Map<md.Delimiter, _Piece>.identity();

  @override
  void writeText() {
    if (pos != start) {
      pieces.add(_Piece(start, pos, source.substring(start, pos)));
    }
    super.writeText();
  }

  @override
  void pushDelimiter(md.Delimiter delimiter) {
    _next = delimiter;
    super.pushDelimiter(delimiter);
  }

  @override
  void addNode(md.Node node) {
    final piece = _Piece(pos, pos, _drawn(node));
    pieces.add(piece);
    _open = (piece, node);
    if (_next case final mark? when identical(mark.node, node)) {
      _marks[mark] = piece;
    }
    _next = null;
    super.addNode(node);
  }

  @override
  void consume(int length) {
    _end(pos + length);
    super.consume(length);
  }

  @override
  void advanceBy(int length) {
    _end(pos + length);
    super.advanceBy(length);
  }

  /// The piece under way ends at [at]: a code span's words stand between its
  /// backquotes, and an address's between `<` and `>`.
  void _end(int at) {
    final (piece, node) = switch (_open) {
      final open? => open,
      null => (null, null),
    };
    if (piece == null) return;
    _open = null;
    piece.to = at;
    final written = source.substring(piece.from, at);
    if (node case md.Element(tag: 'code')) {
      final ticks = _ticks.matchAsPrefix(written)!.end;
      final room = written.length - 2 * ticks - piece.text.length;
      piece
        ..from += ticks + room ~/ 2
        ..to -= ticks + room ~/ 2;
    } else if (written == '<${piece.text}>') {
      piece
        ..from += 1
        ..to -= 1;
    }
  }

  static final _ticks = RegExp('`+');

  /// [opener] and [closer] take [length] of their marks, the nearest to the
  /// words between them.
  void _pairs(md.Delimiter opener, md.Delimiter closer, int length) {
    final before = _marks[opener]!;
    before
      ..to -= length
      ..text = before.text.substring(length);
    final after = _marks[closer]!;
    after
      ..from += length
      ..text = after.text.substring(length);
  }

  /// [opener] and what closed it, up to where the parser is, are a link's or an
  /// image's, whose own words alone are drawn: or, in the place of all of it,
  /// the number of a footnote, [nodes], or what stands for a picture with no
  /// words of its own drawn.
  void _closes(md.Delimiter opener, Iterable<md.Node> nodes) {
    final bracket = _marks[opener]!;
    final whole = switch (nodes) {
      [md.Element(tag: 'sup') && final number] => number.textContent,
      [md.Element(tag: 'img') && final picture]
          when _wordsOf(picture) == null =>
        pictureWordsOf(picture),
      _ => null,
    };
    if (whole == null) {
      bracket.text = '';
      return;
    }
    pieces.removeRange(pieces.indexOf(bracket) + 1, pieces.length);
    bracket
      ..to = pos + 1
      ..text = whole
      ..isOne = true;
  }

  /// What [node] is drawn as, but for what joins its lines ([wordRunsOf]).
  static String _drawn(md.Node node) => switch (node) {
    md.Element(tag: 'br') => '\n',
    md.Element(tag: 'img') => _wordsOf(node) ?? pictureWordsOf(node),
    _ => node.textContent,
  };
}

/// A picture's own words, as written, where the page draws them; null for one
/// drawn as something else ([pictureWordsOf]).
String? _wordsOf(md.Element picture) {
  final words = picture.attributes['alt'] ?? '';
  return words.replaceAll(fileBreaks, ' ') == pictureWordsOf(picture)
      ? words
      : null;
}

/// A syntax whose marks stand around words, telling the parser which of them it
/// takes.
mixin _Marks on md.DelimiterSyntax {
  @override
  Iterable<md.Node>? close(
    md.InlineParser parser,
    md.Delimiter opener,
    md.Delimiter closer, {
    required String tag,
    required List<md.Node> Function() getChildren,
  }) {
    // As the parser picks it: the longest both have.
    final length = [
      for (final each in tags ?? const <md.DelimiterTag>[])
        if (each.indicatorLength <= opener.length &&
            each.indicatorLength <= closer.length)
          each.indicatorLength,
    ].reduce(math.max);
    (parser as _WordsParser)._pairs(opener, closer, length);
    return super.close(
      parser,
      opener,
      closer,
      tag: tag,
      getChildren: getChildren,
    );
  }
}

final class _Star extends md.EmphasisSyntax with _Marks {
  _Star() : super.asterisk();
}

final class _Underscore extends md.EmphasisSyntax with _Marks {
  _Underscore() : super.underscore();
}

final class _Strike extends md.StrikethroughSyntax with _Marks {}

/// A syntax whose words stand in brackets, telling the parser once they turn out
/// to be its own.
mixin _Bracket on md.LinkSyntax {
  @override
  Iterable<md.Node>? close(
    md.InlineParser parser,
    covariant md.SimpleDelimiter opener,
    md.Delimiter? closer, {
    String? tag,
    required List<md.Node> Function() getChildren,
  }) {
    final nodes = super.close(
      parser,
      opener,
      closer,
      tag: tag,
      getChildren: getChildren,
    );
    if (nodes != null) (parser as _WordsParser)._closes(opener, nodes);
    return nodes;
  }
}

final class _Link extends md.LinkSyntax with _Bracket {}

final class _Image extends ImageWordsSyntax with _Bracket {}

/// Where each letter of a text the parser was given stands in the file: from
/// [starts] up to [ends].
typedef _Letters = ({List<int> starts, List<int> ends});

/// Finds where a file's blocks have their words in it. Where what the parser
/// read isn't found letter for letter on the block's own lines, as where a tab
/// was read as the spaces it stands for, it gives none, never a wrong place.
final class _Places {
  _Places(String text, this._document) {
    // As LineSplitter ends a line: at `\n`, `\r\n` or `\r`.
    var from = 0;
    for (final end in _lineEnds.allMatches(text)) {
      _starts.add(from);
      _lines.add(text.substring(from, end.start));
      from = end.end;
    }
    _starts.add(from);
    _lines.add(text.substring(from));
  }

  static final _lineEnds = RegExp(r'\r\n|\n|\r');

  final _Document _document;
  final _starts = <int>[];
  final _lines = <String>[];

  /// The end of line [line], from 1.
  int _endOf(int line) => _starts[line - 1] + _lines[line - 1].length;

  /// The places of a paragraph's or a heading's [words], on [lines].
  MarkdownPlaces? ofWords(
    List<md.Node> words,
    FileLines lines, {
    bool isHeading = false,
  }) {
    if (words.isEmpty) return MarkdownPlaces._([], _endOf(lines.first));
    final read = _document.read[words.first];
    if (read == null) return null;
    // One underlined stands on its line and the one under it.
    final letters = isHeading && lines.first == lines.last
        ? _inHeading(read.text, lines.first)
        : _onLines(read.text, lines);
    return letters == null ? null : _of(words, read.pieces, letters);
  }

  /// The places of the words of each cell of [row], on [line]; null for a cell
  /// the row leaves out.
  List<MarkdownPlaces?> ofRow(md.Element row, int line) {
    final cells = [
      for (final cell in row.children ?? const <md.Node>[])
        if (cell is md.Element) cell.children ?? const <md.Node>[],
    ];
    final texts = [
      for (final cell in cells)
        cell.isEmpty ? '' : _document.read[cell.first]?.text,
    ];
    final written = _lines[line - 1];
    // Its line, past the marks of what the table stands in.
    for (var from = 0; from <= written.length; from++) {
      final found = _cellsOf(written, from);
      final reads = [
        for (final (at, text) in texts.indexed)
          at < found.length ? found[at].text == text : text == '',
      ].every((same) => same);
      if (reads) {
        return [
          for (final (at, cell) in cells.indexed)
            if (at >= found.length)
              null
            else if (cell.isEmpty)
              MarkdownPlaces._([], _starts[line - 1] + found[at].from)
            else
              _of(cell, _document.read[cell.first]!.pieces, (
                starts: [
                  for (final letter in found[at].letters)
                    _starts[line - 1] + letter.at,
                ],
                ends: [
                  for (final letter in found[at].letters)
                    _starts[line - 1] + letter.at + letter.length,
                ],
              )),
        ];
      }
      if (from == written.length || !_holderMarks.contains(written[from])) {
        break;
      }
    }
    return [for (final _ in cells) null];
  }

  /// What may stand before a table's row on its line: a quote's mark, an
  /// item's, and the room around them.
  static const _holderMarks = ' \t>-*+.)0123456789';

  /// The places of [text], a code block's line, on [line]: one between fences
  /// ends its line as it's written; one by its depth may start with what a list
  /// or a quote left of a tab, whose spaces are that tab's.
  MarkdownPlaces? ofCode(String text, int line, {required bool isFenced}) {
    final written = _lines[line - 1];
    final start = _starts[line - 1];
    MarkdownPlaces from(int at, {int tab = 0}) {
      final own = text.length - tab;
      return MarkdownPlaces._([
        if (tab > 0) _Span.one(0, start + at - 1, start + at, letters: tab),
        if (own > 0) _Span.written(tab, start + written.length - own, own),
      ], tab > 0 ? start + at - 1 : start + written.length - own);
    }

    if (isFenced || text.isEmpty) {
      return written.endsWith(text) ? from(0) : null;
    }
    // As markdown 7.4.0's `CodeBlockSyntax` reads its line past what it stands
    // in, whatever marks those are: four columns off, and before the rest the
    // ones left of a tab parted. How many of these it's drawn with says which.
    for (var at = 0; at <= written.length; at++) {
      final depth = _depth.matchAsPrefix(written, at);
      if (depth == null) continue;
      final tab = text.length - (written.length - depth.end);
      if (tab < 0 || tab > 3) continue;
      if (tab > 0 && (at == 0 || written[at - 1] != '\t')) continue;
      if (text == ' ' * tab + written.substring(depth.end)) {
        return from(at, tab: tab);
      }
    }
    return null;
  }

  /// Four columns of room, or as many as there are on a line of room alone.
  static final _depth = RegExp(r'    | {0,3}\t|[ \t]{0,3}$');

  /// Where [text] stands, each of its lines the end of one of [lines] and the
  /// last with no room after it. The line break after one takes all that stands
  /// before the next one's words, as a quote's mark.
  _Letters? _onLines(String text, FileLines lines) {
    final own = text.split('\n');
    if (own.length > lines.last - lines.first + 1) return null;
    final starts = <int>[];
    final ends = <int>[];
    for (final (index, words) in own.indexed) {
      final line = lines.first + index;
      final whole = _lines[line - 1];
      final written = index == own.length - 1 ? whole.trimRight() : whole;
      if (!written.endsWith(words)) return null;
      final from = _starts[line - 1] + written.length - words.length;
      if (index > 0) {
        starts.add(_endOf(line - 1));
        ends.add(from);
      }
      for (var at = 0; at < words.length; at++) {
        starts.add(from + at);
        ends.add(from + at + 1);
      }
    }
    return (starts: starts, ends: ends);
  }

  /// Where [text], the words of a heading on [line], stands: before the `#`s
  /// that may close it.
  _Letters? _inHeading(String text, int line) {
    final written = _lines[line - 1];
    for (
      var at = written.indexOf(text);
      at >= 0;
      at = written.indexOf(text, at + 1)
    ) {
      if (!_closing.hasMatch(written.substring(at + text.length))) continue;
      final from = _starts[line - 1] + at;
      return (
        starts: [for (var each = 0; each < text.length; each++) from + each],
        ends: [for (var each = 1; each <= text.length; each++) from + each],
      );
    }
    return null;
  }

  static final _closing = RegExp(r'^(?:\s+#+)?\s*$');

  /// The cells of a table's row, [line] from [from] on, as markdown 7.4.0's
  /// `TableSyntax` reads them: each one's [text], where it starts, and where
  /// each of its letters stands and how long it's written, a `\|` being one.
  static List<_Cell> _cellsOf(String line, int from) {
    bool white(int at) =>
        at < line.length && (line[at] == ' ' || line[at] == '\t');
    var at = from;
    while (white(at)) {
      at++;
    }
    if (at < line.length && line[at] == '|') {
      at++;
      while (white(at)) {
        at++;
      }
    }
    final cells = <_Cell>[];
    var start = at;
    var text = StringBuffer();
    var letters = <({int at, int length})>[];
    void ends() {
      final own = '$text'.trimRight();
      cells.add((
        text: own,
        from: start,
        letters: letters.sublist(0, own.length),
      ));
      text = StringBuffer();
      letters = [];
    }

    void letter(int length) {
      text.write(line[at + length - 1]);
      letters.add((at: at, length: length));
      at += length;
    }

    while (true) {
      if (at >= line.length) {
        ends();
        return cells;
      }
      if (line[at] == r'\' && at + 1 < line.length) {
        if (line[at + 1] == '|') {
          letter(2);
        } else {
          letter(1);
          letter(1);
        }
      } else if (line[at] == '|') {
        ends();
        at++;
        while (white(at)) {
          at++;
        }
        if (at >= line.length) return cells;
        start = at;
      } else {
        letter(1);
      }
    }
  }

  /// The places of [nodes], what [pieces] made, [letters] giving where each
  /// letter the parser was given stands: null where the two aren't the same
  /// words.
  static MarkdownPlaces? _of(
    List<md.Node> nodes,
    List<_Piece> pieces,
    _Letters letters,
  ) {
    final text = StringBuffer();
    final from = <int>[];
    final to = <int>[];
    for (final piece in pieces) {
      final isWritten = piece.isWritten;
      for (var at = 0; at < piece.text.length; at++) {
        from.add(letters.starts[isWritten ? piece.from + at : piece.from]);
        to.add(letters.ends[isWritten ? piece.from + at : piece.to - 1]);
      }
      text.write(piece.text);
    }
    final read = '$text';
    final spans = <_Span>[];
    final drawn = StringBuffer();
    void letter(String sign, int from, int to) {
      final last = spans.lastOrNull;
      if (last != null && last.isWritten && last.to == from && to == from + 1) {
        last
          ..to = to
          ..letters += 1;
      } else if (last != null && last.from == from && last.to == to) {
        // One written long that makes two, as a sign past the first 65,536.
        last.letters += 1;
      } else {
        spans.add(
          to == from + 1
              ? _Span.written(drawn.length, from, 1)
              : _Span.one(drawn.length, from, to),
        );
      }
      drawn.write(sign);
    }

    var at = 0;
    bool take(String words, {required bool joins}) {
      if (!read.startsWith(words, at)) return false;
      var next = 0;
      void upTo(int end) {
        for (; next < end; next++) {
          letter(words[next], from[at + next], to[at + next]);
        }
      }

      if (joins) {
        for (final gap in fileBreaks.allMatches(words)) {
          upTo(gap.start);
          letter(' ', from[at + gap.start], to[at + gap.end - 1]);
          next = gap.end;
        }
      }
      upTo(words.length);
      at += words.length;
      return true;
    }

    // As [wordRunsOf] reads them.
    bool reads(List<md.Node> nodes) => nodes.every(
      (node) => switch (node) {
        md.Text(:final text) => take(text, joins: true),
        md.Element(tag: 'br') => take('\n', joins: false),
        md.Element(tag: 'img') => take(_WordsParser._drawn(node), joins: true),
        md.Element(:final children?) => reads(children),
        _ => true,
      },
    );
    if (!reads(nodes) || at != read.length) return null;
    // Letter for letter what the block is drawn with, whatever [wordRunsOf]
    // says of a node.
    if ('$drawn' != [for (final run in wordRunsOf(nodes)) run.words].join()) {
      return null;
    }
    return MarkdownPlaces._(spans, letters.starts.first);
  }
}

typedef _Cell = ({
  String text,
  int from,
  List<({int at, int length})> letters,
});
