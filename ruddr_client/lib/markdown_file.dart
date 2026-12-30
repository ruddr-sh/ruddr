/// A Markdown file as Ruddr reads it, for a page of it and for a review (S936;
/// docs.md, *A Markdown file in Files*; review.md, *A Markdown file reads as its
/// page*): the one parse that knows which lines of the file each block stands on
/// (S408, S423). Apart from the client's main library, as it holds no protocol.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:markdown/markdown.dart' as md;

import 'github_alerts.dart';
import 'message_words.dart'
    show
        ImageWordsSyntax,
        LineMarks,
        NearAddressSyntax,
        fileBreaks,
        pictureWordsOf,
        wordRunsOf;

export 'github_alerts.dart' show AlertKind;

part 'src/markdown_blocks.dart';
part 'src/markdown_places.dart';

/// The lines a part of a file stands on, its first and its last, from 1.
typedef FileLines = ({int first, int last});

/// [markdown]'s nodes as a page draws them, its words escaped for HTML, and the
/// [lines] each block drawn stands on, at any depth, as the words of a paragraph
/// a tight list drew bare do. The parse is GitHub's flavour, its lists and
/// quotes parsed by [_Starts]' syntaxes, GitHub's own, which tell it what they
/// hold.
({List<md.Node> nodes, Map<md.Node, FileLines> lines}) markdownNodesOf(
  String markdown,
) {
  final lines = LineSplitter.split(markdown).map(md.Line.new).toList();
  final starts = _Starts(lines);
  final document = md.Document(
    blockSyntaxes: [
      starts,
      ..._gitHubs(starts),
      // Ahead of the parser's own too, which comes after only a blank
      // line's, which reads no HTML.
      starts.html,
    ],
    // A message's own link of an address with no dot in its name.
    inlineSyntaxes: [NearAddressSyntax()],
    extensionSet: _inlines,
  );
  final nodes = document.parseLineList(lines);
  return (nodes: nodes, lines: _linesOf(nodes, starts));
}

/// GitHub's syntaxes for blocks, those that hold others and a fence's telling
/// [starts] what they parsed.
List<md.BlockSyntax> _gitHubs(_Starts starts) => [
  // First, as it asks: it reads no line but an alert's marker.
  starts.alert,
  for (final syntax in md.ExtensionSet.gitHubFlavored.blockSyntaxes)
    switch (syntax) {
      md.UnorderedListWithCheckboxSyntax() => starts.unordered,
      md.OrderedListWithCheckboxSyntax() => starts.ordered,
      md.FencedCodeBlockSyntax() => starts.fence,
      _ => syntax,
    },
  // Ahead of the parser's own quote syntax, which comes after those of
  // a blank line, HTML, a heading and an indented line: none of them
  // reads a quote's line, so no line is read otherwise.
  starts.quote,
];

/// GitHub's syntaxes for words.
final _inlines = md.ExtensionSet(
  const [],
  md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
);

/// A block a parser began: its [first] line and its [last] that isn't
/// blank, of the lines the parser reads, from 0, the line after it,
/// [end], and the [syntax] that parsed it.
typedef _Block = ({int first, int last, int end, md.BlockSyntax syntax});

/// Where each block of a parse begins, as each of its parsers comes to it
/// (S408): put first among the parser's syntaxes, it sees each line a
/// parser starts a block at, and parses none. A line starts one when
/// nothing waits unconsumed before it; the syntax that ran last before
/// the next start is the block's, as the parser keeps it
/// ([md.BlockParser.currentSyntax]). The parsers of what a list's items
/// and a quote hold read lines of their own, the item's or the quote's,
/// and each is kept as theirs ([held]; S423), as GitHub's own list and
/// quote syntaxes parse them, telling it ([unordered], [ordered],
/// [quote]).
final class _Starts extends md.BlockSyntax {
  _Starts(this.lines);

  /// The lines the file's top level parses.
  final List<md.Line> lines;

  /// Each parser's starts, its line and the syntax that ran last before
  /// it, the parsers in the order they began.
  final _starts = Map<md.BlockParser, List<(int, md.BlockSyntax?)>>.identity();

  /// Where each line stands in the lines a parser reads, by those lines.
  final _index = Map<List<md.Line>, Map<md.Line, int>>.identity();

  /// The lists and quotes being parsed, the innermost last: its syntax,
  /// and the parsers of what it holds, as they begin.
  final _holding = <(md.BlockSyntax, List<md.BlockParser>)>[];

  /// The parsers of what each list's items, or a quote, hold, in order:
  /// an item that holds no line has none.
  final held = Map<md.Element, List<md.BlockParser>>.identity();

  /// GitHub's syntax for a list of `-`, `*` or `+` items, telling [held].
  late final unordered = _UnorderedList(this);

  /// GitHub's syntax for a list of numbered items, telling [held]: one
  /// markdown 7.4.0 doesn't come to, as [unordered] reads both kinds, by
  /// the same `listPattern`, and comes first.
  late final ordered = _OrderedList(this);

  /// The parser's syntax for a quote, telling [held].
  late final quote = _Quote(this);

  /// The syntax for one of GitHub's alerts, telling [held].
  late final alert = _Alert(this);

  /// The parser's syntax for a block of HTML, telling [words].
  late final html = _Html(this);

  /// The parser's syntax for a code block between fences, telling [fenced].
  late final fence = _Fence(this);

  /// The code blocks that stand between fences, the rest by their depth.
  final fenced = Set<md.Node>.identity();

  /// What stands for each block a page can't draw ([_Undrawn]), and what it is.
  final undrawn = Map<md.Node, MarkdownUndrawn>.identity();

  /// The lines of each link's and each footnote's definition, and which it is
  /// ([define]).
  final definitions = <({FileLines lines, MarkdownUndrawn kind})>[];

  /// The text each block of HTML was drawn as (S423): words of no
  /// paragraph, though they stand among a paragraph's in a tight list's
  /// item.
  final words = Set<md.Node>.identity();

  /// The parser of the file's top level, once it began.
  md.BlockParser? get top => switch (_starts.keys.firstOrNull) {
    final parser? when identical(parser.lines, lines) => parser,
    _ => null,
  };

  @override
  RegExp get pattern => _none;

  @override
  bool canEndBlock(md.BlockParser parser) => false;

  @override
  bool canParse(md.BlockParser parser) {
    if (!parser.isDone && parser.linesToConsume.length == 1) {
      final starts = _starts[parser] ??= [];
      if (starts.isEmpty) {
        if (_holding.lastOrNull case (
          final syntax,
          final parsers,
        ) when identical(parser.parentSyntax, syntax)) {
          parsers.add(parser);
        }
      }
      final index = _index[parser.lines] ??= Map.identity()
        ..addAll({for (final (at, line) in parser.lines.indexed) line: at});
      starts.add((index[parser.current]!, parser.currentSyntax));
    }
    return false;
  }

  @override
  md.Node? parse(md.BlockParser parser) => null;

  /// What [parse] parses with [syntax], a list or a quote, kept in [held]
  /// with the parsers of what it holds.
  md.Node _parsed(md.BlockSyntax syntax, md.Node Function() parse) {
    final parsers = <md.BlockParser>[];
    _holding.add((syntax, parsers));
    final node = parse();
    _holding.removeLast();
    if (node is md.Element) held[node] = parsers;
    return node;
  }

  /// What [parse] parses with [syntax], a list, kept in [held] ([_parsed]): one
  /// whose last item holds nothing, with a blank line under it, as close as it
  /// stands. The parser takes that line for one between its items, which only sets
  /// them apart where another item or more of this one follows.
  md.Node _listed(
    md.BlockParser parser,
    md.BlockSyntax syntax,
    md.Node Function() parse,
  ) {
    final first = at(parser);
    final list = _parsed(syntax, parse);
    final parsers = held[list];
    if (parsers == null || parsers.isEmpty) return list;
    if (!parsers.last.lines.every((line) => line.isBlankLine)) return list;
    final end = parser.isDone ? parser.lines.length : at(parser);
    final isSpaced =
        parsers.take(parsers.length - 1).any((it) => it.encounteredBlankLine) ||
        _itemStarts(
          parser.lines,
          first,
          end - 1,
        ).skip(1).any((item) => parser.lines[item.at - 1].isBlankLine);
    if (!isSpaced) _close(list as md.Element);
    return list;
  }

  /// Takes the words of [list]'s items out of their paragraphs, as the parser's own
  /// list syntax does of a list with no blank line in it (markdown 7.4.0's
  /// `ListSyntax.parse`).
  static void _close(md.Element list) {
    for (final item in list.children!) {
      if (item case md.Element(:final children?, :final attributes)) {
        final isTask = attributes['class'] == 'task-list-item';
        md.Node? before;
        for (var at = 0; at < children.length; at++) {
          final child = children[at];
          if (child case md.Element(tag: 'p', children: final words?)) {
            if (before is md.Element && !isTask) words.insert(0, md.Text('\n'));
            children
              ..removeAt(at)
              ..insertAll(at, words);
          }
          before = child;
        }
      }
    }
  }

  /// The line each one [put] stands for, as its parser was given it.
  final _given = Map<md.Line, md.Line>.identity();

  /// Puts [line] at [at] of the lines [parser] reads, in the place of the one
  /// there, which it hasn't come to.
  void put(md.BlockParser parser, int at, md.Line line) {
    final before = parser.lines[at];
    _given[line] = _given[before] ?? before;
    parser.lines[at] = line;
    _index[parser.lines]![line] = at;
  }

  /// The lines [parser] was given, whatever was [put] in their place.
  List<md.Line> given(md.BlockParser parser) => [
    for (final line in parser.lines) _given[line] ?? line,
  ];

  /// Where the line [parser] is at stands in the lines it reads.
  int at(md.BlockParser parser) => _index[parser.lines]![parser.current]!;

  /// Keeps where each definition [parser] read stands ([definitions]), [inFile]
  /// giving a line of its in the file.
  void define(md.BlockParser parser, int Function(int line) inFile) {
    for (final each in _began(parser)) {
      if (_isDefinition(each.syntax)) {
        definitions.add((
          lines: (
            first: inFile(each.first) + 1,
            last: inFile(each.last) + 1,
          ),
          kind: each.syntax is md.FootnoteDefSyntax
              ? MarkdownUndrawn.footnote
              : MarkdownUndrawn.definition,
        ));
      }
    }
  }

  static bool _isDefinition(md.BlockSyntax syntax) =>
      syntax is md.LinkReferenceDefinitionSyntax ||
      syntax is md.FootnoteDefSyntax;

  /// The blocks [parser] began, in order. A run of blank lines, a link's
  /// definition and a footnote's are none: no block of the page holds
  /// them where they stand.
  List<_Block> blocks(md.BlockParser parser) => [
    for (final each in _began(parser))
      if (!_isDefinition(each.syntax)) each,
  ];

  /// What [parser] began, in order, but its blank lines.
  List<_Block> _began(md.BlockParser parser) {
    final starts = _starts[parser] ?? const [];
    final lines = parser.lines;
    final blocks = <_Block>[];
    final ends = [for (final (line, _) in starts.skip(1)) line, lines.length];
    final syntaxes = [
      for (final (_, syntax) in starts.skip(1)) syntax,
      parser.currentSyntax,
    ];
    for (final (index, (first, _)) in starts.indexed) {
      final end = ends[index];
      if (end <= first) continue;
      final syntax = syntaxes[index];
      if (syntax == null || syntax is md.EmptyBlockSyntax) continue;
      var last = end - 1;
      while (last > first && lines[last].isBlankLine) {
        last--;
      }
      blocks.add((first: first, last: last, end: end, syntax: syntax));
    }
    return blocks;
  }
}

/// A pattern that matches no line.
final _none = RegExp(r'(?!)');

/// GitHub's syntax for a list of `-`, `*` or `+` items, as it parses,
/// telling [_Starts] the parsers of what its items hold.
final class _UnorderedList extends md.UnorderedListWithCheckboxSyntax {
  _UnorderedList(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) =>
      _starts._listed(parser, this, () => super.parse(parser));
}

/// GitHub's syntax for a list of numbered items, as it parses, telling
/// [_Starts] the parsers of what its items hold.
final class _OrderedList extends md.OrderedListWithCheckboxSyntax {
  _OrderedList(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) =>
      _starts._listed(parser, this, () => super.parse(parser));
}

/// The parser's syntax for a quote, as it parses, telling [_Starts] the
/// parser of what it holds.
final class _Quote extends md.BlockquoteSyntax {
  _Quote(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) =>
      _starts._parsed(this, () => super.parse(parser));
}

/// The syntax for one of GitHub's alerts, as it parses, telling [_Starts] the
/// parser of what it holds.
final class _Alert extends AlertSyntax {
  _Alert(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) =>
      _starts._parsed(this, () => super.parse(parser));
}

/// The parser's syntax for a code block between fences, as it parses, telling
/// [_Starts] which it is.
final class _Fence extends md.FencedCodeBlockSyntax {
  _Fence(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) {
    final node = super.parse(parser);
    _starts.fenced.add(node);
    return node;
  }
}

/// The parser's syntax for a block of HTML, as it parses, telling
/// [_Starts] the text it drew.
final class _Html extends md.HtmlBlockSyntax {
  _Html(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) {
    final node = super.parse(parser);
    _starts.words.add(node);
    return node;
  }
}

/// The lines of each block drawn among [nodes], a file's top-level blocks,
/// as [starts] found them in order, and of what each holds, at any depth
/// ([_placed]). An HTML block's text at the top, and the footnotes the parser
/// puts last, have none. Where the blocks found don't pair with the nodes, one
/// by one, none has: a block whose lines aren't known isn't opened, rather
/// than opened at the wrong ones.
Map<md.Node, FileLines> _linesOf(List<md.Node> nodes, _Starts starts) {
  final lines = Map<md.Node, FileLines>.identity();
  final top = starts.top;
  if (top == null) return lines;
  final drawn = [
    for (final node in nodes)
      if (node is! md.Element ||
          node.tag != 'section' ||
          node.attributes['class'] != 'footnotes')
        node,
  ];
  final blocks = starts.blocks(top);
  if (drawn.length != blocks.length) return lines;
  starts.define(top, (line) => line);
  for (final (index, node) in drawn.indexed) {
    if (node is! md.Element) continue;
    _placed(node, top.lines, blocks[index], (line) => line, starts, lines);
  }
  return lines;
}

/// Keeps in [named] where [element], [block] of the lines a parser read,
/// [lines], stands in the file, [inFile] giving a line's there, from 0.
/// Then places a list's items ([_items]), and what a quote holds, as the
/// parser of it read the quote's lines, one by one, from its first
/// ([_held]).
void _placed(
  md.Element element,
  List<md.Line> lines,
  _Block block,
  int Function(int line) inFile,
  _Starts starts,
  Map<md.Node, FileLines> named,
) {
  named[element] = (
    first: inFile(block.first) + 1,
    last: inFile(block.last) + 1,
  );
  if (element.tag == 'ul' || element.tag == 'ol') {
    _items(element, lines, block, inFile, starts, named);
  } else if (starts.held[element] case [final parser]
      when element.tag == 'blockquote' &&
          _reads(starts.given(parser), lines, block.first, block.end - 1)) {
    _held(
      element.children ?? const [],
      parser,
      (line) => inFile(block.first + line),
      starts,
      named,
    );
  }
}

/// Keeps in [named] each item of [list], [block] of the lines a parser read,
/// [lines], [inFile] giving a line's place in the file: from its marker's to
/// its last that isn't blank, those of what it holds among them (S423). Then
/// places what each item holds ([_held]), as its own parser read the item's
/// lines: from its marker's, or from the next when the parser dropped that one
/// ([_itemStarts]), up to the next item's, its last blank ones dropped, but a
/// lone one; an item left no line has no parser, nor one whose parser's lines
/// turn out to be the next item's. Where its items found don't pair with the
/// list's, none is placed, nor what an item holds whose parser's lines aren't
/// the item's ([_reads]).
void _items(
  md.Element list,
  List<md.Line> lines,
  _Block block,
  int Function(int line) inFile,
  _Starts starts,
  Map<md.Node, FileLines> named,
) {
  final items = [
    for (final child in list.children ?? const <md.Node>[])
      if (child case md.Element(tag: 'li')) child,
  ];
  final itemStarts = _itemStarts(lines, block.first, block.last);
  if (itemStarts.length != items.length) return;
  final parsers = starts.held[list] ?? const [];
  // Each item's lines its own parser read: from its marker's, or from the
  // next when the parser dropped that one, up to the next item's.
  final read = [
    for (final (index, (:at, :dropped)) in itemStarts.indexed)
      (
        from: dropped ? at + 1 : at,
        end: index + 1 < itemStarts.length
            ? itemStarts[index + 1].at
            : block.end,
      ),
  ];
  var next = 0;
  for (final (index, item) in items.indexed) {
    final at = itemStarts[index].at;
    final (:from, :end) = read[index];
    var last = end - 1;
    while (last > at && lines[last].isBlankLine) {
      last--;
    }
    named[item] = (first: inFile(at) + 1, last: inFile(last) + 1);
    final left =
        end - from == 1 ||
        [for (var line = from; line < end; line++) lines[line]].any(
          (line) => !line.isBlankLine,
        );
    if (!left || next == parsers.length) continue;
    final parser = parsers[next];
    final given = starts.given(parser);
    if (!_reads(given, lines, from, end - 1)) {
      // An item the parser left no line after all, as a task's box alone
      // after a marker that held nothing, which it takes off: the parser
      // is the next item's when it reads as that one's.
      if (read.elementAtOrNull(index + 1) case (
        :final from,
        :final end,
      ) when _reads(given, lines, from, end - 1)) {
        continue;
      }
      next++;
      continue;
    }
    next++;
    _held(
      item.children ?? const [],
      parser,
      (line) => inFile(from + line),
      starts,
      named,
    );
  }
}

/// Places each block [parser] began among [drawn], what an item or a
/// quote holds, the two in order ([_placed]), [inFile] giving a line of
/// its in the file. A paragraph a tight list drew as its words alone
/// stands on its lines as each of those words does, up to a block or the
/// text a block of HTML was drawn as, which stands on its own lines
/// (S423). Where they don't pair, none is placed.
void _held(
  List<md.Node> drawn,
  md.BlockParser parser,
  int Function(int line) inFile,
  _Starts starts,
  Map<md.Node, FileLines> named,
) {
  bool block(md.Node node) =>
      node is md.Element && _blockTags.contains(node.tag);
  final paired = <(List<md.Node>, _Block)>[];
  bool words(md.Node node) => !block(node) && !starts.words.contains(node);
  var at = 0;
  for (final each in starts.blocks(parser)) {
    if (each.syntax is md.ParagraphSyntax &&
        at < drawn.length &&
        words(drawn[at])) {
      final from = at;
      while (at < drawn.length && words(drawn[at])) {
        at++;
      }
      paired.add((drawn.sublist(from, at), each));
      continue;
    }
    // A task's box, before an item's first block when that isn't its
    // words.
    while (at < drawn.length && words(drawn[at])) {
      at++;
    }
    if (each.syntax is md.HtmlBlockSyntax) {
      if (at == drawn.length || !starts.words.contains(drawn[at])) return;
      paired.add(([drawn[at++]], each));
      continue;
    }
    if (at == drawn.length || !block(drawn[at])) return;
    final element = drawn[at] as md.Element;
    if ((each.syntax is md.ParagraphSyntax) != (element.tag == 'p')) return;
    paired.add(([element], each));
    at++;
  }
  if (drawn.skip(at).any(block)) return;
  starts.define(parser, inFile);
  for (final (nodes, each) in paired) {
    if (nodes case [final md.Element element] when block(element)) {
      _placed(element, parser.lines, each, inFile, starts, named);
    } else {
      for (final node in nodes) {
        named[node] = (
          first: inFile(each.first) + 1,
          last: inFile(each.last) + 1,
        );
      }
    }
  }
}

/// The tags of the elements markdown's syntaxes draw a block as: a
/// paragraph, a heading, code, a quote, a list, a break and a table; and what
/// stands for one a page can't draw ([_Undrawn]).
const _blockTags = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'pre',
  'blockquote',
  'ul',
  'ol',
  'hr',
  'table',
  _undrawnTag,
};

/// Whether [inner]'s lines, those a parser read of what an item or a quote
/// holds, are [outer]'s from [from] on, up to [end]: each the end of its
/// line that the parser kept past a marker, a quote's `>` or a depth, or
/// the whole of it.
bool _reads(List<md.Line> inner, List<md.Line> outer, int from, int end) {
  for (final (at, mine) in inner.indexed) {
    if (from + at > end) return false;
    if (!outer[from + at].content.endsWith(mine.content)) return false;
  }
  return true;
}

/// Where each item of the list on [lines] from [first] to [last] starts,
/// as the parser's own list syntax reads them (markdown 7.4.0's
/// `ListSyntax.parse`): a line that isn't blank, holds a list's marker, and
/// doesn't stand as deep as the item before it holds its content, which
/// goes on in it; from each item's marker, its content's depth. A list's
/// marker is up to three spaces, then `-`, `*` or `+`, or up to nine digits
/// and `.` or `)`, then a space, a tab, or the line's end (its
/// `listPattern`), on no thematic break (its `hrPattern`). Each start
/// says whether the parser [dropped] its line from the lines the item's
/// own parser reads, as it drops a blank one: one whose marker holds
/// nothing after it, or a task's box alone (its `_removeLeadingEmptyLine`).
List<({int at, bool dropped})> _itemStarts(
  List<md.Line> lines,
  int first,
  int last,
) {
  final starts = <({int at, bool dropped})>[];
  int? depth;
  for (var at = first; at <= last; at++) {
    final line = lines[at];
    if (line.isBlankLine) continue;
    if (depth != null && depth <= _depthOf(line)) continue;
    if (_breakLine.hasMatch(line.content)) break;
    final marker = _listMarker.firstMatch(line.content);
    if (marker == null) continue;
    final item = _itemOn(line, marker[1] ?? '');
    starts.add((at: at, dropped: item.dropped));
    depth = item.depth;
  }
  return starts;
}

/// How deep [line] stands: its spaces, and each tab to the next stop of 4,
/// and what's left of a tab its parser took part of, as the parser counts
/// it.
int _depthOf(md.Line line) {
  var length = 0;
  for (final unit in line.content.codeUnits) {
    if (unit == 0x20) {
      length++;
    } else if (unit == 0x09) {
      length += 4 - length % 4;
    } else {
      break;
    }
  }
  return length + (line.tabRemaining ?? 0);
}

/// The item [line] starts, its [digits] those of an ordered list's marker,
/// as the parser reads it: how deep its content stands, the whitespace
/// before its marker, the marker and one space or tab, then the whitespace
/// before its words, but those as one when they're none, or four or more,
/// and what's left of a tab its parser took part of; and whether its line
/// is [dropped] from what the item holds: what follows the marker's space
/// or tab is whitespace alone, or a task's box and whitespace alone.
({int depth, bool dropped}) _itemOn(md.Line line, String digits) {
  final text = line.content;
  bool white(int at) =>
      at < text.length && (text[at] == ' ' || text[at] == '\t');
  var at = 0;
  while (white(at)) {
    at++;
  }
  final before = at;
  at += digits.length + 1;
  var blank = true;
  var words = 0;
  var content = '';
  if (at < text.length) {
    at++;
    content = text.substring(at);
    final from = at;
    while (white(at)) {
      at++;
    }
    words = at - from;
    if (at < text.length) blank = false;
  }
  final marker = before + digits.length + 2;
  return (
    depth: blank || words >= 4
        ? marker
        : marker + words + (line.tabRemaining ?? 0),
    dropped: blank || _blank.hasMatch(content.replaceFirst(_taskBox, '')),
  );
}

/// A task's box, as markdown's list syntax reads one where an item's
/// content starts.
final _taskBox = RegExp(r'^ {0,3}\[[ xX]\][ \t]');

/// A blank line, as markdown's `emptyPattern` reads one.
final _blank = RegExp(r'^[ \t]*$');

/// A list's marker, as markdown's `listPattern` reads one.
final _listMarker = RegExp(
  r'^[ ]{0,3}(?:(\d{1,9})[\.)]|[*+-])(?:[ \t]+(.*))?$',
);

/// A thematic break, as markdown's `hrPattern` reads one.
final _breakLine = RegExp(r'^ {0,3}([-*_])[ \t]*\1[ \t]*\1(?:\1|[ \t])*$');
