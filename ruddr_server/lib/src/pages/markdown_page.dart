import 'dart:convert';

import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/message_words.dart' show NearAddressSyntax;
import 'package:ruddr_client/page_kit.dart';

/// The page the server draws of [markdown], a Markdown file (S93; pages.md,
/// A Markdown file is a page), as the chat draws a message's Markdown: the
/// same parser and flavour, GitHub's (flutter_markdown_plus's), in the
/// app's text, as the chat's page shows the agent's words (shell.md,
/// Formatted messages), at a reading width, in both themes. Its first
/// heading is its `<title>`. Each line of a code block is an element of its
/// own, and what a block holds, but a link, lets a click through to it, so
/// a note's element is the line or block it's on. Each block names its
/// lines in the file ([markdownLines]; S408), which Edit opens.
String markdownPage(String markdown) {
  final (:nodes, lines: _) = _drawn(markdown);
  final title = _firstHeading(nodes)?.trim();
  return '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
${title == null || title.isEmpty ? '' : '<title>${title.replaceAll(RegExp(r'\s+'), ' ')}</title>\n'}<link rel="stylesheet" href="$_fonts">
<style>
$markdownPageStyle</style>
</head>
<body>
<main class="md">
${md.renderToHtml(nodes)}
</main>
</body>
</html>
''';
}

/// A block of a Markdown page drawn again, as the page draws it (S408;
/// docs.md, Read, Edit, Markdown): [markdown], the page's whole file with
/// your changes, drawn as [markdownPage] draws it, and of it what your
/// block's lines, [from] to [to], from 1, became: each block that starts
/// among them, in order. A list that starts among them stands whole for a
/// block that wasn't one of a list's items, as a paragraph you made a list
/// of; for an [item] you edited, and wherever it starts before them or
/// goes on past them, its items stand, as the page draws them, even the
/// one item of a list of one. An item or a quote that starts before them
/// stands as the blocks it holds, at any depth (S423): a nested item you
/// edited stands alone, and with what your edit made of it beside it, as
/// a paragraph its item holds now. So a block closed after an edit stands
/// in its place drawn in the page's own context, its links' definitions
/// and its list's spacing, and a block your edit split stands as its
/// parts; null for none there. No second drawer of Markdown: the page's
/// own.
String? markdownBlock(
  String markdown, {
  required int from,
  required int to,
  required bool item,
}) {
  final (:nodes, :lines) = _drawn(markdown);
  final found = <md.Node>[];
  void find(List<md.Node> nodes) {
    for (final node in nodes) {
      final list = node is md.Element && (node.tag == 'ul' || node.tag == 'ol');
      if (lines[node] case (
        :final first,
        :final last,
      ) when first >= from && first <= to && !(list && (item || last > to))) {
        found.add(node);
      } else if (node case md.Element(
        tag: 'ul' || 'ol' || 'li' || 'blockquote',
        :final children?,
      )) {
        find(children);
      }
    }
  }

  find(nodes);
  if (found.isEmpty) return null;
  return md.renderToHtml(found);
}

/// The attribute a block's element names its lines in, as `12-14`: its
/// first and last line in the file, from 1 (S408; docs.md, Build notes).
/// A block is a top-level heading, paragraph, table, code block or quote,
/// and each list item at any depth, in a list or a quote (S423): an
/// item's lines hold those of the items it holds, and each of those names
/// its own. Its lines say where it sits, not what it says: a version's
/// comparison leaves them out.
const markdownLines = 'data-lines';

/// A block's first and last line in the file, from 1.
typedef _Lines = ({int first, int last});

/// [markdown]'s nodes as a page draws them, each code block's lines
/// apart ([_codeLines]) and each block naming its lines ([_named]), and
/// the [lines] each block drawn stands on, at any depth, named or not, as
/// the words of a paragraph a tight list drew bare do.
/// The parse is GitHub's flavour, its lists and quotes parsed by
/// [_Starts]' syntaxes, GitHub's own, which tell it what they hold.
({List<md.Node> nodes, Map<md.Node, _Lines> lines}) _drawn(
  String markdown,
) {
  final lines = LineSplitter.split(markdown).map(md.Line.new).toList();
  final starts = _Starts(lines);
  final document = md.Document(
    blockSyntaxes: [
      starts,
      for (final syntax in md.ExtensionSet.gitHubFlavored.blockSyntaxes)
        switch (syntax) {
          md.UnorderedListWithCheckboxSyntax() => starts.unordered,
          md.OrderedListWithCheckboxSyntax() => starts.ordered,
          _ => syntax,
        },
      // Ahead of the parser's own quote syntax, which comes after those of
      // a blank line, HTML, a heading and an indented line: none of them
      // reads a quote's line, so no line is read otherwise.
      starts.quote,
      // Ahead of the parser's own too, which comes after only a blank
      // line's, which reads no HTML.
      starts.html,
    ],
    // A message's own link of an address with no dot in its name.
    inlineSyntaxes: [NearAddressSyntax()],
    extensionSet: md.ExtensionSet(
      const [],
      md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
    ),
  );
  final nodes = document.parseLineList(lines);
  final named = _named(nodes, starts);
  _codeLines(nodes);
  return (nodes: nodes, lines: named);
}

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

  /// The lines the page's top level parses.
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

  /// The parser's syntax for a block of HTML, telling [words].
  late final html = _Html(this);

  /// The text each block of HTML was drawn as (S423): words of no
  /// paragraph, though they stand among a paragraph's in a tight list's
  /// item.
  final words = Set<md.Node>.identity();

  /// The parser of the page's top level, once it began.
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

  /// The blocks [parser] began, in order. A run of blank lines, a link's
  /// definition and a footnote's are none: no block of the page holds
  /// them where they stand.
  List<_Block> blocks(md.BlockParser parser) {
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
      if (syntax == null ||
          syntax is md.EmptyBlockSyntax ||
          syntax is md.LinkReferenceDefinitionSyntax ||
          syntax is md.FootnoteDefSyntax) {
        continue;
      }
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
      _starts._parsed(this, () => super.parse(parser));
}

/// GitHub's syntax for a list of numbered items, as it parses, telling
/// [_Starts] the parsers of what its items hold.
final class _OrderedList extends md.OrderedListWithCheckboxSyntax {
  _OrderedList(this._starts);

  final _Starts _starts;

  @override
  md.Node parse(md.BlockParser parser) =>
      _starts._parsed(this, () => super.parse(parser));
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

/// Names on each of [nodes], the page's top-level blocks, its lines
/// ([markdownLines]) in the file, from 1, as [starts] found them in order,
/// and on each list item at any depth, its own ([_placed]). Returns the
/// lines of each block drawn, at any depth, named or not. An HTML block's
/// text, and the footnotes the parser puts last, name none. Where the
/// blocks found don't pair with the nodes, one by one, none is named: a
/// block whose lines aren't known isn't opened, rather than opened at the
/// wrong ones.
Map<md.Node, _Lines> _named(List<md.Node> nodes, _Starts starts) {
  final lines = Map<md.Node, _Lines>.identity();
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
  for (final (index, node) in drawn.indexed) {
    if (node is! md.Element) continue;
    final block = blocks[index];
    node.attributes[markdownLines] = '${block.first + 1}-${block.last + 1}';
    _placed(node, top.lines, block, (line) => line, starts, lines);
  }
  return lines;
}

/// Keeps in [named] where [element], [block] of the lines a parser read,
/// [lines], stands in the file, [inFile] giving a line's there, from 0.
/// Then names a list's items their lines ([_items]), and places what a
/// quote holds, as the parser of it read the quote's lines, one by one,
/// from its first ([_held]).
void _placed(
  md.Element element,
  List<md.Line> lines,
  _Block block,
  int Function(int line) inFile,
  _Starts starts,
  Map<md.Node, _Lines> named,
) {
  named[element] = (
    first: inFile(block.first) + 1,
    last: inFile(block.last) + 1,
  );
  if (element.tag == 'ul' || element.tag == 'ol') {
    _items(element, lines, block, inFile, starts, named);
  } else if (starts.held[element] case [final parser]
      when element.tag == 'blockquote' &&
          _reads(parser.lines, lines, block.first, block.end - 1)) {
    _held(
      element.children ?? const [],
      parser,
      (line) => inFile(block.first + line),
      starts,
      named,
    );
  }
}

/// Names on each item of [list], [block] of the lines a parser read,
/// [lines], its lines in the file ([markdownLines]), [inFile] giving a
/// line's there: from its marker's to its last that isn't blank, those of
/// what it holds among them (S423). Then places what each item holds
/// ([_held]), as its own parser read the item's lines: from its marker's,
/// or from the next when the parser dropped that one ([_itemStarts]), up
/// to the next item's, its last blank ones dropped, but a lone one; an
/// item left no line has no parser, nor one whose parser's lines turn out
/// to be the next item's. Where its items found don't pair with the
/// list's, none is named, nor what an item holds whose parser's lines
/// aren't the item's ([_reads]).
void _items(
  md.Element list,
  List<md.Line> lines,
  _Block block,
  int Function(int line) inFile,
  _Starts starts,
  Map<md.Node, _Lines> named,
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
    item.attributes[markdownLines] = '${inFile(at) + 1}-${inFile(last) + 1}';
    final left =
        end - from == 1 ||
        [for (var line = from; line < end; line++) lines[line]].any(
          (line) => !line.isBlankLine,
        );
    if (!left || next == parsers.length) continue;
    final parser = parsers[next];
    if (!_reads(parser.lines, lines, from, end - 1)) {
      // An item the parser left no line after all, as a task's box alone
      // after a marker that held nothing, which it takes off: the parser
      // is the next item's when it reads as that one's.
      if (read.elementAtOrNull(index + 1) case (
        :final from,
        :final end,
      ) when _reads(parser.lines, lines, from, end - 1)) {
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
  Map<md.Node, _Lines> named,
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
/// paragraph, a heading, code, a quote, a list, a break and a table.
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

/// The app's families, the kit's ([kitFonts]), as an attribute holds
/// them.
final _fonts = kitFonts.replaceAll('&', '&amp;');

/// Each code block's text in [nodes], as lines of their own
/// (`<span class="ln">`), the last line's end left out.
void _codeLines(List<md.Node> nodes) {
  for (final node in nodes) {
    if (node case md.Element(
      tag: 'pre',
      children: [
        md.Element(tag: 'code', children: [md.Text(:final text)]) && final code,
      ],
    )) {
      final lines = text.endsWith('\n')
          ? text.substring(0, text.length - 1).split('\n')
          : text.split('\n');
      code.children!
        ..clear()
        ..addAll([
          for (final line in lines)
            md.Element('span', [md.Text(line)])..attributes['class'] = 'ln',
        ]);
    } else if (node case md.Element(:final children?)) {
      _codeLines(children);
    }
  }
}

/// The text of the first heading in [nodes], as HTML escapes it; null for
/// none.
String? _firstHeading(List<md.Node> nodes) {
  for (final node in nodes) {
    if (node is! md.Element) continue;
    if (RegExp(r'^h[1-6]$').hasMatch(node.tag)) return node.textContent;
    if (node.children case final children?) {
      if (_firstHeading(children) case final heading?) return heading;
    }
  }
  return null;
}

/// The look a Markdown page carries: the kit's tokens in both themes
/// ([kitTokens]; S208), and the chat's Markdown as the agent's words show
/// on its page (shell.md, Formatted messages; design/chat P1 C, P5 and
/// P6), at the reading size and with the headings of a Markdown page's
/// drawing (design/gallery/index.html, `.mdp`).
const markdownPageStyle =
    '''
${kitTokens}html, body { margin: 0; background: var(--page); }
.md { box-sizing: border-box; max-width: 760px; margin: 0 auto; padding: 26px 28px 48px;
      font: 14.5px/1.6 var(--font-ui); color: var(--ink-2); overflow-wrap: break-word; }
.md > :first-child { margin-top: 0; }
.md :is(h1, h2, h3, h4, h5, h6) { font-weight: 600; letter-spacing: -.01em; color: var(--ink); }
.md h1 { margin: 0 0 14px; font-size: 24px; line-height: 1.25; }
.md h2 { margin: 26px 0 10px; font-size: 18px; line-height: 1.3; }
.md h3 { margin: 22px 0 8px; font-size: 15.5px; line-height: 1.4; }
.md :is(h4, h5, h6) { margin: 18px 0 6px; font-size: 14.5px; line-height: 1.5; }
.md :is(p, ul, ol, pre, table, blockquote) { margin: 0 0 12px; }
.md :is(ul, ol) { padding-left: 20px; }
.md ul { list-style: disc; }
.md ol { list-style: decimal; }
.md li::marker { color: var(--ink-3); }
.md li { margin: 0 0 8px; }
.md li :is(ul, ol) { margin: 6px 0 0; }
.md li > p { margin: 0 0 6px; }
.md :is(strong, b) { font-weight: 600; color: var(--ink); }
.md a { color: inherit; text-decoration: underline; text-decoration-color: var(--accent); text-underline-offset: 2px; }
.md code { font: 13px/1.4 var(--font-code); color: var(--code); }
.md pre { box-sizing: border-box; width: fit-content; max-width: 100%; overflow-x: auto; padding: 7px 10px;
          border-radius: 8px; background: var(--surface); box-shadow: inset 0 0 0 1px var(--line); }
.md pre code { color: var(--ink); line-height: 1.5; white-space: pre; }
.md pre .ln { display: block; min-height: 1.5em; }
.md table { display: block; width: fit-content; max-width: 100%; overflow-x: auto; padding: 4px 10px;
            border-radius: 8px; background: var(--surface); border-collapse: collapse; font-size: 12.5px; }
.md :is(th, td) { padding: 4px 14px 5px 0; border-bottom: 1px solid var(--line); text-align: left; white-space: nowrap; }
.md tr:last-child > td { border-bottom: 0; }
.md th { font-weight: 600; color: var(--ink-2); }
.md blockquote { padding-left: 10px; box-shadow: inset 2px 0 0 var(--line-2); color: var(--ink-2); }
.md hr { margin: 20px 0; border: 0; border-top: 1px solid var(--line); }
.md img { max-width: 100%; }
/* A note's element is the line or block it's on: what a block holds lets a
   click through to it, but a link, and a code block's lines take their own. */
.md :is(strong, b, em, i, del, s, u, code, img, input, span, sup, sub, kbd, mark, small, abbr, td, th) { pointer-events: none; }
.md :is(a, pre .ln) { pointer-events: auto; }
''';
